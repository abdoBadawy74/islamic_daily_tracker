package com.islamictracker.islamic_daily_tracker

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Posts a regular, dismissible prayer notification (no foreground service).
 *
 * Used when:
 *  - adhan sound is off (nothing to play, so no service is needed);
 *  - adhan audio finished or was stopped, so the prayer stays visible;
 *  - a foreground service can't be started (Android 12+ inexact alarm,
 *    ForegroundServiceStartNotAllowedException).
 *
 * Notification IDs: 30000 + modeIndex*10 + prayerIndex (30000-30099), so each
 * prayer/mode replaces its previous notification.
 */
object PrayerNotifier {
    private const val CHANNEL_SOUND = "prayer_alerts_v1"
    private const val CHANNEL_SILENT = "prayer_alerts_silent_v1"
    private const val ID_BASE = 30000

    private val PRAYERS = listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")

    fun notificationId(prayerName: String, mode: String): Int {
        val prayerIdx = PRAYERS.indexOf(prayerName).let { if (it < 0) 9 else it }
        val modeIdx = when (mode) {
            "pre_prayer" -> 1
            "iqama" -> 2
            else -> 0
        }
        return ID_BASE + modeIdx * 10 + prayerIdx
    }

    fun texts(prayerName: String, mode: String): Pair<String, String> = when (mode) {
        "pre_prayer" -> Pair(
            "اقتربت صلاة $prayerName",
            "متبقي 15 دقيقة على أذان $prayerName"
        )
        "iqama" -> Pair(
            "حان الآن وقت إقامة صلاة $prayerName",
            "قد قامت الصلاة • «الصلاة خير موضوع»"
        )
        else -> Pair(
            "حان الآن وقت صلاة $prayerName",
            "حيّ على الصلاة، حيّ على الفلاح • لا تنسَ تسجيل صلاتك"
        )
    }

    private fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val sound = NotificationChannel(
            CHANNEL_SOUND,
            "تنبيهات الصلاة",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "تنبيه وقت الصلاة عند تعذر تشغيل الأذان"
            enableVibration(true)
        }
        val silent = NotificationChannel(
            CHANNEL_SILENT,
            "تنبيهات الصلاة (بدون صوت)",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "تنبيه وقت الصلاة بدون صوت"
            setSound(null, null)
            enableVibration(true)
        }
        manager.createNotificationChannel(sound)
        manager.createNotificationChannel(silent)
    }

    /**
     * @param withSound true → default notification sound (used when the adhan
     *   itself could not be played); false → silent (sound off, or adhan
     *   already played).
     */
    fun post(context: Context, prayerName: String, mode: String, withSound: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        try {
            ensureChannels(context)
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context, 2, openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val (title, text) = texts(prayerName, mode)
            val builder = NotificationCompat.Builder(
                context,
                if (withSound) CHANNEL_SOUND else CHANNEL_SILENT
            )
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(text)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setContentIntent(openPending)
                .setAutoCancel(true)
            if (!withSound) {
                builder.setSilent(true)
            }
            NotificationManagerCompat.from(context)
                .notify(notificationId(prayerName, mode), builder.build())
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS not granted.
        } catch (_: Exception) {
        }
    }
}
