package com.islamictracker.islamic_daily_tracker

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.content.ContextCompat

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prayerName = intent.getStringExtra(AdhanForegroundService.EXTRA_PRAYER_NAME) ?: "الصلاة"
        val adhanKey = intent.getStringExtra(AdhanForegroundService.EXTRA_ADHAN_KEY) ?: "adhan_qatami"
        val customPath = intent.getStringExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH) ?: ""
        val customIqamaPath = intent.getStringExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH) ?: ""
        val adhanEnabled = intent.getBooleanExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, true)
        val mode = intent.getStringExtra(AdhanForegroundService.EXTRA_MODE) ?: "adhan"
        val alarmId = intent.getIntExtra("alarmId", -1)
        val repeatDaily = intent.getBooleanExtra("repeatDaily", false)

        val serviceIntent = Intent(context, AdhanForegroundService::class.java).apply {
            action = AdhanForegroundService.ACTION_START
            putExtra(AdhanForegroundService.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AdhanForegroundService.EXTRA_ADHAN_KEY, adhanKey)
            putExtra(AdhanForegroundService.EXTRA_CUSTOM_PATH, customPath)
            putExtra(AdhanForegroundService.EXTRA_CUSTOM_IQAMA_PATH, customIqamaPath)
            putExtra(AdhanForegroundService.EXTRA_ADHAN_ENABLED, adhanEnabled)
            putExtra(AdhanForegroundService.EXTRA_MODE, mode)
        }
        ContextCompat.startForegroundService(context, serviceIntent)

        // Reschedule for next day (+24h)
        if (repeatDaily && alarmId >= 0) {
            val nextTrigger = System.currentTimeMillis() + 24L * 60L * 60L * 1000L
            scheduleExact(
                context = context,
                alarmId = alarmId,
                triggerAtMillis = nextTrigger,
                prayerName = prayerName,
                adhanKey = adhanKey,
                customPath = customPath,
                customIqamaPath = customIqamaPath,
                adhanEnabled = adhanEnabled,
                mode = mode,
                repeatDaily = true
            )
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
            mode: String,
            repeatDaily: Boolean
        ) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AdhanReceiver::class.java).apply {
                putExtra("alarmId", alarmId)
                putExtra("repeatDaily", repeatDaily)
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

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
            }
        }

        fun cancel(context: Context, alarmId: Int) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AdhanReceiver::class.java)
            val pending = PendingIntent.getBroadcast(
                context,
                alarmId,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.cancel(pending)
        }
    }
}
