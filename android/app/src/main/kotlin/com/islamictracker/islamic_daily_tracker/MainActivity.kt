package com.islamictracker.islamic_daily_tracker

import android.content.Intent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.islamictracker/adhan_alarm"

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
                    else -> result.notImplemented()
                }
            }
    }
}
