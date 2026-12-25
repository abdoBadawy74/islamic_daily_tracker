package com.islamictracker.islamic_daily_tracker

import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import android.view.KeyEvent
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Must share audio_service's FlutterEngine (the plugin comes in through
 * quran_library). With a plain FlutterActivity the plugin starts a second,
 * hidden engine that runs main() again: both copies then create the database
 * on first launch and one fails with SQLITE_BUSY, leaving a blank home.
 */
class MainActivity : AudioServiceActivity() {
    private val channelName = "com.islamictracker/adhan_alarm"

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (AdhanForegroundService.isPlaying &&
            event.action == KeyEvent.ACTION_DOWN &&
            (event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
                event.keyCode == KeyEvent.KEYCODE_VOLUME_UP)
        ) {
            val stopIntent = Intent(this, AdhanForegroundService::class.java).apply {
                action = AdhanForegroundService.ACTION_STOP
            }
            startService(stopIntent)
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedulePrayerAdhan" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val triggerAtMillis = call.argument<Long>("triggerAtMillis") ?: 0L
                        val prayerName = call.argument<String>("prayerName") ?: "الصلاة"
                        val adhanKey = call.argument<String>("adhanKey") ?: "adhan_qatami"
                        val customPath = call.argument<String>("customPath") ?: ""
                        val customIqamaPath = call.argument<String>("customIqamaPath") ?: ""
                        val adhanEnabled = call.argument<Boolean>("adhanEnabled") ?: true
                        val mode = call.argument<String>("mode") ?: "adhan"

                        AdhanReceiver.scheduleExact(
                            context = this,
                            alarmId = id,
                            triggerAtMillis = triggerAtMillis,
                            prayerName = prayerName,
                            adhanKey = adhanKey,
                            customPath = customPath,
                            customIqamaPath = customIqamaPath,
                            adhanEnabled = adhanEnabled,
                            mode = mode
                        )
                        result.success(true)
                    }
                    "schedulePrayerAlarms" -> {
                        // Replaces the whole rolling schedule (next N days of
                        // one-shot alarms computed in Dart) and persists it.
                        val adhanKey = call.argument<String>("adhanKey") ?: "adhan_qatami"
                        val customPath = call.argument<String>("customPath") ?: ""
                        val customIqamaPath = call.argument<String>("customIqamaPath") ?: ""
                        val adhanEnabled = call.argument<Boolean>("adhanEnabled") ?: true
                        val raw = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                        val entries = raw.mapNotNull { m ->
                            val id = (m["id"] as? Number)?.toInt()
                            val trigger = (m["triggerAtMillis"] as? Number)?.toLong()
                            if (id == null || trigger == null) {
                                null
                            } else {
                                PrayerAlarmScheduler.Entry(
                                    id = id,
                                    triggerAtMillis = trigger,
                                    prayerName = (m["prayerName"] as? String) ?: "الصلاة",
                                    mode = (m["mode"] as? String) ?: "adhan",
                                    adhanKey = adhanKey,
                                    customPath = customPath,
                                    customIqamaPath = customIqamaPath,
                                    adhanEnabled = adhanEnabled
                                )
                            }
                        }
                        PrayerAlarmScheduler.replaceAll(this, entries)
                        result.success(entries.size)
                    }
                    "cancelAllPrayerAlarms" -> {
                        PrayerAlarmScheduler.cancelAll(this)
                        result.success(true)
                    }
                    "cancelPrayerAdhan" -> {
                        val id = call.argument<Int>("id") ?: 0
                        AdhanReceiver.cancel(this, id)
                        result.success(true)
                    }
                    "testAdhanNow" -> {
                        val adhanKey = call.argument<String>("adhanKey") ?: "adhan_qatami"
                        val customPath = call.argument<String>("customPath") ?: ""
                        val customIqamaPath = call.argument<String>("customIqamaPath") ?: ""
                        val adhanEnabled = call.argument<Boolean>("adhanEnabled") ?: true
                        val mode = call.argument<String>("mode") ?: "adhan"

                        val serviceIntent = Intent(this, AdhanForegroundService::class.java).apply {
                            action = AdhanForegroundService.ACTION_START
                            putExtra(AdhanForegroundService.EXTRA_PRAYER_NAME, "الظهر")
                            putExtra(AdhanForegroundService.EXTRA_ADHAN_KEY, adhanKey)
                            putExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH, customPath)
                            putExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH, customIqamaPath)
                            putExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, adhanEnabled)
                            putExtra(AdhanForegroundService.EXTRA_MODE, mode)
                        }
                        try {
                            ContextCompat.startForegroundService(this, serviceIntent)
                        } catch (_: Exception) {
                            PrayerNotifier.post(this, "الظهر", mode, withSound = true)
                        }
                        result.success(true)
                    }
                    "stopAdhan" -> {
                        val stopIntent = Intent(this, AdhanForegroundService::class.java).apply {
                            action = AdhanForegroundService.ACTION_STOP
                        }
                        startService(stopIntent)
                        result.success(true)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "openBatterySettings" -> result.success(openBatterySettings())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Opens the system battery-optimisation list, or the app's own settings
     * page when a device lacks it. Google Play restricts the direct
     * REQUEST_IGNORE_BATTERY_OPTIMIZATIONS prompt; these need no permission.
     */
    private fun openBatterySettings(): Boolean {
        val intents = listOf(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null)
            )
        )
        return intents.any { intent ->
            try {
                startActivity(intent)
                true
            } catch (_: Exception) {
                false
            }
        }
    }
}
