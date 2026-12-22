package com.islamictracker.islamic_daily_tracker

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Schedules the list of one-shot prayer alarms computed in Dart (exact epoch
 * millis per prayer/day) and persists it in SharedPreferences so it can be
 * restored after a reboot, app update, or time/timezone change.
 *
 * Request-code ranges (see lib/core/services/prayer_alarm_schedule.dart):
 *   10000-12999  current prayer alarms (base + day*100 + kind*10 + prayer)
 *   500-504, 600-604, 700-704  legacy daily-repeating alarms (cancelled here)
 */
object PrayerAlarmScheduler {
    private const val PREFS = "adhan_alarm_schedule"
    private const val KEY_ALARMS = "alarms_json"

    private val LEGACY_IDS: List<Int> =
        (500..504).toList() + (600..604).toList() + (700..704).toList()

    data class Entry(
        val id: Int,
        val triggerAtMillis: Long,
        val prayerName: String,
        val mode: String,
        val adhanKey: String,
        val customPath: String,
        val customIqamaPath: String,
        val adhanEnabled: Boolean
    )

    /** Cancels everything previously scheduled, then schedules and persists [entries]. */
    fun replaceAll(context: Context, entries: List<Entry>) {
        cancelAll(context)
        val now = System.currentTimeMillis()
        val future = entries.filter { it.triggerAtMillis > now }
        for (e in future) {
            scheduleEntry(context, e)
        }
        save(context, future)
    }

    /** Re-arms persisted alarms that are still in the future (boot, update, time change). */
    fun restore(context: Context) {
        val now = System.currentTimeMillis()
        val future = load(context).filter { it.triggerAtMillis > now }
        for (e in future) {
            scheduleEntry(context, e)
        }
        save(context, future)
    }

    fun cancelAll(context: Context) {
        for (e in load(context)) {
            AdhanReceiver.cancel(context, e.id)
        }
        for (id in LEGACY_IDS) {
            AdhanReceiver.cancel(context, id)
        }
        save(context, emptyList())
    }

    private fun scheduleEntry(context: Context, e: Entry) {
        AdhanReceiver.scheduleExact(
            context = context,
            alarmId = e.id,
            triggerAtMillis = e.triggerAtMillis,
            prayerName = e.prayerName,
            adhanKey = e.adhanKey,
            customPath = e.customPath,
            customIqamaPath = e.customIqamaPath,
            adhanEnabled = e.adhanEnabled,
            mode = e.mode
        )
    }

    private fun save(context: Context, entries: List<Entry>) {
        val arr = JSONArray()
        for (e in entries) {
            val o = JSONObject()
            o.put("id", e.id)
            o.put("triggerAtMillis", e.triggerAtMillis)
            o.put("prayerName", e.prayerName)
            o.put("mode", e.mode)
            o.put("adhanKey", e.adhanKey)
            o.put("customPath", e.customPath)
            o.put("customIqamaPath", e.customIqamaPath)
            o.put("adhanEnabled", e.adhanEnabled)
            arr.put(o)
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS, arr.toString())
            .apply()
    }

    private fun load(context: Context): List<Entry> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, null) ?: return emptyList()
        val result = mutableListOf<Entry>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                result.add(
                    Entry(
                        id = o.getInt("id"),
                        triggerAtMillis = o.getLong("triggerAtMillis"),
                        prayerName = o.optString("prayerName", "الصلاة"),
                        mode = o.optString("mode", "adhan"),
                        adhanKey = o.optString("adhanKey", "adhan_qatami"),
                        customPath = o.optString("customPath", ""),
                        customIqamaPath = o.optString("customIqamaPath", ""),
                        adhanEnabled = o.optBoolean("adhanEnabled", true)
                    )
                )
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return result
    }
}
