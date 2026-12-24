package com.islamictracker.islamic_daily_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restores the persisted prayer alarms after a reboot, an app update, a
 * clock/timezone change, or when the exact-alarm permission is granted
 * (AlarmManager drops alarms on reboot and when that permission changes).
 */
class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.intent.action.QUICKBOOT_POWERON",
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED" -> {
                try {
                    PrayerAlarmScheduler.restore(context)
                } catch (_: Exception) {
                }
            }
        }
    }
}
