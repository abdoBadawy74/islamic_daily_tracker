package com.islamictracker.islamic_daily_tracker

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.content.ContextCompat

/**
 * Fires one pre-computed prayer alarm. Alarms are one-shot: the following
 * days are already scheduled by [PrayerAlarmScheduler] from times computed in
 * Dart, so nothing is re-armed here (re-arming at now+24h made the adhan
 * drift as prayer times shift daily).
 */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prayerName = intent.getStringExtra(AdhanForegroundService.EXTRA_PRAYER_NAME) ?: "الصلاة"
        val adhanKey = intent.getStringExtra(AdhanForegroundService.EXTRA_ADHAN_KEY) ?: "adhan_qatami"
        val customPath = intent.getStringExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH) ?: ""
        val customIqamaPath = intent.getStringExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH) ?: ""
        val adhanEnabled = intent.getBooleanExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, true)
        val mode = intent.getStringExtra(AdhanForegroundService.EXTRA_MODE) ?: "adhan"

        // Sound off: a regular notification is enough, no service needed.
        if (!adhanEnabled) {
            PrayerNotifier.post(context, prayerName, mode, withSound = false)
            return
        }

        // Android 12+: a foreground service may only be started from an
        // exact alarm (when exact alarms are allowed). Otherwise post a
        // regular high-priority notification instead of crashing.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if (!alarmManager.canScheduleExactAlarms()) {
                PrayerNotifier.post(context, prayerName, mode, withSound = true)
                return
            }
        }

        val serviceIntent = Intent(context, AdhanForegroundService::class.java).apply {
            action = AdhanForegroundService.ACTION_START
            putExtra(AdhanForegroundService.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AdhanForegroundService.EXTRA_ADHAN_KEY, adhanKey)
            putExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH, customPath)
            putExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH, customIqamaPath)
            putExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, adhanEnabled)
            putExtra(AdhanForegroundService.EXTRA_MODE, mode)
        }
        try {
            ContextCompat.startForegroundService(context, serviceIntent)
        } catch (_: Exception) {
            // e.g. ForegroundServiceStartNotAllowedException (API 31+).
            PrayerNotifier.post(context, prayerName, mode, withSound = true)
        }
    }

    companion object {
        fun scheduleExact(
            context: Context,
            alarmId: Int,
            triggerAtMillis: Long,
            prayerName: String,
            adhanKey: String,
            customPath: String,
            customIqamaPath: String,
            adhanEnabled: Boolean,
            mode: String
        ) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AdhanReceiver::class.java).apply {
                putExtra("alarmId", alarmId)
                putExtra(AdhanForegroundService.EXTRA_PRAYER_NAME, prayerName)
                putExtra(AdhanForegroundService.EXTRA_ADHAN_KEY, adhanKey)
                putExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH, customPath)
                putExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH, customIqamaPath)
                putExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, adhanEnabled)
                putExtra(AdhanForegroundService.EXTRA_MODE, mode)
            }
            val pending = PendingIntent.getBroadcast(
                context,
                alarmId,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
                } else {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
                }
            } catch (_: SecurityException) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
            }
        }

        fun cancel(context: Context, alarmId: Int) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AdhanReceiver::class.java)
            val pending = PendingIntent.getBroadcast(
                context,
                alarmId,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pending != null) {
                alarmManager.cancel(pending)
                pending.cancel()
            }
        }
    }
}
