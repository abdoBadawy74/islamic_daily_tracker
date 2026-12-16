package com.islamictracker.islamic_daily_tracker

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.database.ContentObserver
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationCompat
import java.io.File

class AdhanForegroundService : Service() {

    private var mediaPlayer: MediaPlayer? = null
    private var volumeObserver: ContentObserver? = null
    private var initialAlarmVol: Int = -1
    private var initialMusicVol: Int = -1
    private var initialRingVol: Int = -1

    companion object {
        const val ACTION_START = "ACTION_START_ADHAN"
        const val ACTION_STOP = "ACTION_STOP_ADHAN"
        const val EXTRA_PRAYER_NAME = "prayerName"
        const val EXTRA_ADHAN_KEY = "adhanKey"
        const val EXTRA_CUSTOM_PATH = "customPath"
        const val EXTRA_ADHAN_ENABLED = "adhanEnabled"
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
        val adhanEnabled = intent?.getBooleanExtra(EXTRA_ADHAN_ENABLED, true) ?: true

        createNotificationChannel()
        val notification = buildNotification(prayerName)
        startForeground(NOTIF_ID, notification)

        if (adhanEnabled) {
            playAdhan(adhanKey, customPath)
            registerVolumeButtonObserver()
        } else {
            Handler(Looper.getMainLooper()).postDelayed({ stopAdhanAndService() }, 5000)
        }

        return START_NOT_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "تشغيل الأذان",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "إشعار تشغيل الأذان وقت الصلاة"
                setSound(null, null)
                enableVibration(true)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(prayerName: String): android.app.Notification {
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

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("حان الآن وقت صلاة $prayerName")
            .setContentText("حيّ على الصلاة، حيّ على الفلاح • اضغط زر الصوت لإيقاف الأذان")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setContentIntent(openPending)
            .addAction(0, "إيقاف الأذان", stopPending)
            .setAutoCancel(true)
            .build()
    }

    private fun playAdhan(adhanKey: String, customPath: String) {
        try {
            mediaPlayer?.release()
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )

            if (adhanKey == "custom" && customPath.isNotEmpty() && File(customPath).exists()) {
                player.setDataSource(customPath)
            } else {
                val resId = when (adhanKey) {
                    "adhan_afasy" -> R.raw.adhan_afasy
                    "adhan_hamathani" -> R.raw.adhan_hamathani
                    else -> R.raw.adhan_qatami
                }
                val uri = Uri.parse("android.resource://$packageName/$resId")
                player.setDataSource(this, uri)
            }

            player.setOnCompletionListener {
                stopAdhanAndService()
            }
            player.setOnErrorListener { _, _, _ ->
                stopAdhanAndService()
                true
            }
            player.prepare()
            player.start()
            mediaPlayer = player
        } catch (_: Exception) {
            stopAdhanAndService()
        }
    }

    private fun registerVolumeButtonObserver() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        initialAlarmVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
        initialMusicVol = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
        initialRingVol = audioManager.getStreamVolume(AudioManager.STREAM_RING)

        val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                super.onChange(selfChange)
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

    private fun stopAdhanAndService() {
        try {
            volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
            volumeObserver = null
        } catch (_: Exception) {}

        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
            mediaPlayer = null
        } catch (_: Exception) {}

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        try {
            volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
        } catch (_: Exception) {}
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
