package com.islamictracker.islamic_daily_tracker

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File
import java.util.Calendar
import java.util.Locale

class AdhanForegroundService : Service() {

    private var mediaPlayer: MediaPlayer? = null
    private var tts: TextToSpeech? = null
    private var volumeObserver: ContentObserver? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var mediaSession: MediaSession? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var playbackStartedAtMs: Long = 0L
    private var initialAlarmVol: Int = -1
    private var initialMusicVol: Int = -1
    private var initialRingVol: Int = -1

    // After the service stops, leave a regular dismissible notification so
    // the prayer alert doesn't vanish (adhan finished/stopped, or sound off).
    private var leaveNotificationOnStop: Boolean = false
    private var currentPrayerName: String = "الصلاة"
    private var currentMode: String = "adhan"

    companion object {
        @Volatile
        var isPlaying: Boolean = false
        const val ACTION_START = "ACTION_START_ADHAN"
        const val ACTION_STOP = "ACTION_STOP_ADHAN"
        private const val ACTION_VOLUME_CHANGED = "android.media.VOLUME_CHANGED_ACTION"
        const val EXTRA_PRAYER_NAME = "prayerName"
        const val EXTRA_ADHAN_KEY = "adhanKey"
        const val EXTRA_CUSTOM_PATH = "customPath"
        const val EXTRA_ADHAN_ENABLED = "adhanEnabled"
        const val EXTRA_MODE = "mode" // "adhan" | "pre_prayer" | "iqama"
        const val EXTRA_CUSTOM_IQAMA_PATH = "customIqamaPath"
        private const val CHANNEL_ID = "adhan_playback_service_v1"
        private const val NOTIF_ID = 777
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopAdhanAndService()
            return START_NOT_STICKY
        }

        val prayerName = intent?.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
        val adhanKey = intent?.getStringExtra(EXTRA_ADHAN_KEY) ?: "adhan_qatami"
        val customPath = intent?.getStringExtra(EXTRA_CUSTOM_PATH) ?: ""
        val customIqamaPath = intent?.getStringExtra(EXTRA_CUSTOM_IQAMA_PATH) ?: ""
        val adhanEnabled = intent?.getBooleanExtra(EXTRA_ADHAN_ENABLED, true) ?: true
        val mode = intent?.getStringExtra(EXTRA_MODE) ?: "adhan"

        currentPrayerName = prayerName
        currentMode = mode
        leaveNotificationOnStop = mode == "adhan" || !adhanEnabled

        try {
            createNotificationChannel()
            val notification = buildNotification(prayerName, mode)
            startForeground(NOTIF_ID, notification)
        } catch (_: Exception) {
            // Foreground start refused (e.g. background-start restrictions):
            // fall back to a regular notification with sound.
            leaveNotificationOnStop = false
            PrayerNotifier.post(this, prayerName, mode, withSound = true)
            stopSelf()
            return START_NOT_STICKY
        }

        if (!adhanEnabled) {
            // Nothing to play: swap the service notification for a regular one.
            stopAdhanAndService()
            return START_NOT_STICKY
        }

        when (mode) {
            "pre_prayer" -> {
                if (adhanEnabled) {
                    val isFriday = Calendar.getInstance().get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY
                    val preKey = when (prayerName) {
                        "الفجر" -> "pre_fajr"
                        "الظهر" -> if (isFriday) "pre_jummah" else "pre_dhuhr"
                        "الجمعة" -> "pre_jummah"
                        "العصر" -> "pre_asr"
                        "المغرب" -> "pre_maghrib"
                        "العشاء" -> "pre_isha"
                        else -> ""
                    }
                    if (preKey.isNotEmpty()) {
                        playRawOrCustom(preKey, "")
                    } else {
                        speakArabicPhrase("اقتربت صلاة $prayerName")
                    }
                    registerVolumeButtonObserver()
                }
            }
            "iqama" -> {
                if (adhanEnabled) {
                    if (customIqamaPath.isNotEmpty() && File(customIqamaPath).exists()) {
                        playRawOrCustom("custom", customIqamaPath)
                    } else {
                        playRawOrCustom("iqama_hosary", "")
                    }
                    registerVolumeButtonObserver()
                }
            }
            else -> {
                if (adhanEnabled) {
                    val isFriday = Calendar.getInstance().get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY
                    val introKey = when (prayerName) {
                        "الفجر" -> "adhan_intro_fajr"
                        "الظهر" -> if (isFriday) "adhan_intro_jummah" else "adhan_intro_dhuhr"
                        "الجمعة" -> "adhan_intro_jummah"
                        "العصر" -> "adhan_intro_asr"
                        "المغرب" -> "adhan_intro_maghrib"
                        "العشاء" -> "adhan_intro_isha"
                        else -> ""
                    }
                    if (introKey.isNotEmpty()) {
                        playRawOrCustom(introKey, "", onComplete = {
                            if (isPlaying) playRawOrCustom(adhanKey, customPath)
                        })
                    } else {
                        playRawOrCustom(adhanKey, customPath)
                    }
                    registerVolumeButtonObserver()
                }
            }
        }

        return START_NOT_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "تشغيل الأذان والإقامة",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "إشعار تشغيل الأذان والإقامة والتنبيه قبل الصلاة"
                setSound(null, null)
                enableVibration(true)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(prayerName: String, mode: String): android.app.Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, AdhanForegroundService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this, 1, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val (title, text, actionLabel) = when (mode) {
            "pre_prayer" -> Triple(
                "اقتربت صلاة $prayerName",
                "متبقي 15 دقيقة على أذان $prayerName",
                "إيقاف"
            )
            "iqama" -> Triple(
                "حان الآن وقت إقامة صلاة $prayerName",
                "قد قامت الصلاة • «الصلاة خير موضوع»",
                "إيقاف الإقامة"
            )
            else -> Triple(
                "حان الآن وقت صلاة $prayerName",
                "حيّ على الصلاة، حيّ على الفلاح • اضغط زر الصوت لإيقاف الأذان",
                "إيقاف الأذان"
            )
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setContentIntent(openPending)
            .addAction(0, actionLabel, stopPending)
            .setAutoCancel(true)
            .build()
    }

    private fun speakArabicPhrase(phrase: String) {
        try {
            tts?.shutdown()
            tts = TextToSpeech(this) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    val arLocale = Locale("ar", "EG")
                    val res = tts?.setLanguage(arLocale)
                    if (res == TextToSpeech.LANG_MISSING_DATA || res == TextToSpeech.LANG_NOT_SUPPORTED) {
                        playFallbackChime()
                        return@TextToSpeech
                    }
                    // Prefer a male Arabic voice if available on the device TTS engine
                    val arabicVoices = tts?.voices
                        ?.filter { it.locale.language == "ar" }
                        ?: emptyList()
                    fun isMaleVoice(name: String): Boolean {
                        val n = name.lowercase(Locale.ROOT)
                        if (n.contains("female")) return false
                        return n.contains("male") ||
                            n.contains("-arc-") ||
                            n.contains("-ard-") ||
                            n.contains("-are-") ||
                            n.contains("-arm-") ||
                            n.contains("_m_")
                    }
                    val maleVoice = arabicVoices.firstOrNull {
                        !it.isNetworkConnectionRequired && isMaleVoice(it.name)
                    } ?: arabicVoices.firstOrNull { isMaleVoice(it.name) }

                    if (maleVoice != null) {
                        tts?.voice = maleVoice
                        tts?.setPitch(0.95f)
                    } else {
                        tts?.setPitch(0.80f)
                    }
                    // Slow, calm tone for pre-prayer alerts
                    tts?.setSpeechRate(0.70f)

                    tts?.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build()
                    )
                    tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {}
                        override fun onDone(utteranceId: String?) {
                            Handler(Looper.getMainLooper()).post { stopAdhanAndService() }
                        }
                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) {
                            Handler(Looper.getMainLooper()).post { stopAdhanAndService() }
                        }
                    })
                    val params = Bundle()
                    params.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_ALARM)
                    tts?.speak(phrase, TextToSpeech.QUEUE_FLUSH, params, "spoken_alert")
                } else {
                    playFallbackChime()
                }
            }
        } catch (_: Exception) {
            playFallbackChime()
        }
    }

    private fun playFallbackChime() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            player.setDataSource(this, uri)
            player.setOnCompletionListener { stopAdhanAndService() }
            player.prepare()
            player.start()
            mediaPlayer = player
        } catch (_: Exception) {
            stopAdhanAndService()
        }
    }

    private fun playRawOrCustom(
        key: String,
        customPath: String,
        onComplete: (() -> Unit)? = null
    ) {
        try {
            mediaPlayer?.release()
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )

            if (key == "custom" && customPath.isNotEmpty() && File(customPath).exists()) {
                player.setDataSource(customPath)
            } else {
                val resId = when (key) {
                    "adhan_afasy" -> R.raw.adhan_afasy
                    "adhan_hamathani" -> R.raw.adhan_hamathani
                    "iqama_hosary" -> R.raw.iqama_hosary
                    "pre_fajr" -> R.raw.pre_fajr
                    "pre_dhuhr" -> R.raw.pre_dhuhr
                    "pre_asr" -> R.raw.pre_asr
                    "pre_maghrib" -> R.raw.pre_maghrib
                    "pre_isha" -> R.raw.pre_isha
                    "pre_jummah" -> R.raw.pre_jummah
                    "adhan_intro_fajr" -> R.raw.adhan_intro_fajr
                    "adhan_intro_dhuhr" -> R.raw.adhan_intro_dhuhr
                    "adhan_intro_asr" -> R.raw.adhan_intro_asr
                    "adhan_intro_maghrib" -> R.raw.adhan_intro_maghrib
                    "adhan_intro_isha" -> R.raw.adhan_intro_isha
                    "adhan_intro_jummah" -> R.raw.adhan_intro_jummah
                    else -> R.raw.adhan_qatami
                }
                val uri = Uri.parse("android.resource://$packageName/$resId")
                player.setDataSource(this, uri)
            }

            player.setOnCompletionListener {
                if (onComplete != null) {
                    onComplete()
                } else {
                    stopAdhanAndService()
                }
            }
            player.setOnErrorListener { _, _, _ ->
                if (onComplete != null) {
                    onComplete()
                } else {
                    stopAdhanAndService()
                }
                true
            }
            player.prepare()
            player.start()
            mediaPlayer = player
        } catch (_: Exception) {
            if (onComplete != null) {
                onComplete()
            } else {
                stopAdhanAndService()
            }
        }
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "islamic_daily_tracker:adhan_wakelock"
            ).apply {
                setReferenceCounted(false)
                acquire(5 * 60 * 1000L)
            }
        } catch (_: Exception) {}
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
            wakeLock = null
        } catch (_: Exception) {}
    }

    private fun setupMediaSessionForVolumeStop() {
        try {
            mediaSession?.release()
            val session = MediaSession(this, "MihrabAdhanSession")
            val state = PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_STOP or
                        PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE
                )
                .setState(PlaybackState.STATE_PLAYING, 0L, 1.0f)
                .build()
            session.setPlaybackState(state)
            session.setCallback(object : MediaSession.Callback() {
                override fun onStop() {
                    stopAdhanAndService()
                }
                override fun onPause() {
                    stopAdhanAndService()
                }
            })
            // Remote VolumeProvider makes Android route hardware volume buttons
            // straight here even when the screen is off / locked (MIUI/HyperOS/OneUI).
            val volumeProvider = object : VolumeProvider(
                VOLUME_CONTROL_RELATIVE,
                100,
                50
            ) {
                override fun onAdjustVolume(direction: Int) {
                    if (direction == 0) return
                    if (System.currentTimeMillis() - playbackStartedAtMs < 150L) return
                    Handler(Looper.getMainLooper()).post { stopAdhanAndService() }
                }
            }
            session.setPlaybackToRemote(volumeProvider)
            session.isActive = true
            mediaSession = session
        } catch (_: Exception) {}
    }

    private fun releaseMediaSession() {
        try {
            mediaSession?.isActive = false
            mediaSession?.release()
            mediaSession = null
        } catch (_: Exception) {}
    }

    private fun registerVolumeButtonObserver() {
        isPlaying = true
        playbackStartedAtMs = System.currentTimeMillis()
        acquireWakeLock()
        setupMediaSessionForVolumeStop()

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        initialAlarmVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
        initialMusicVol = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
        initialRingVol = audioManager.getStreamVolume(AudioManager.STREAM_RING)

        if (volumeReceiver == null) {
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    if (intent?.action != ACTION_VOLUME_CHANGED) return
                    if (System.currentTimeMillis() - playbackStartedAtMs < 150L) return
                    Handler(Looper.getMainLooper()).post { stopAdhanAndService() }
                }
            }
            try {
                ContextCompat.registerReceiver(
                    this,
                    receiver,
                    IntentFilter(ACTION_VOLUME_CHANGED),
                    ContextCompat.RECEIVER_EXPORTED
                )
                volumeReceiver = receiver
            } catch (_: Exception) {}
        }

        if (volumeObserver == null) {
            val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
                override fun onChange(selfChange: Boolean) {
                    super.onChange(selfChange)
                    if (System.currentTimeMillis() - playbackStartedAtMs < 150L) return
                    val curAlarm = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
                    val curMusic = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                    val curRing = audioManager.getStreamVolume(AudioManager.STREAM_RING)
                    if (curAlarm != initialAlarmVol || curMusic != initialMusicVol || curRing != initialRingVol) {
                        stopAdhanAndService()
                    }
                }
            }
            contentResolver.registerContentObserver(
                Settings.System.CONTENT_URI,
                true,
                observer
            )
            volumeObserver = observer
        }
    }

    private fun stopAdhanAndService() {
        isPlaying = false
        releaseMediaSession()
        try {
            volumeReceiver?.let { unregisterReceiver(it) }
            volumeReceiver = null
        } catch (_: Exception) {}

        try {
            volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
            volumeObserver = null
        } catch (_: Exception) {}

        releaseWakeLock()

        try {
            tts?.stop()
            tts?.shutdown()
            tts = null
        } catch (_: Exception) {}

        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
            mediaPlayer = null
        } catch (_: Exception) {}

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {}

        if (leaveNotificationOnStop) {
            leaveNotificationOnStop = false
            PrayerNotifier.post(this, currentPrayerName, currentMode, withSound = false)
        }
        stopSelf()
    }

    override fun onDestroy() {
        isPlaying = false
        releaseMediaSession()
        try {
            volumeReceiver?.let { unregisterReceiver(it) }
            volumeReceiver = null
        } catch (_: Exception) {}
        try {
            volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
            volumeObserver = null
        } catch (_: Exception) {}
        releaseWakeLock()
        try {
            tts?.shutdown()
        } catch (_: Exception) {}
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
