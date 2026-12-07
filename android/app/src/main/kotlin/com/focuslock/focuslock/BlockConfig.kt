package com.focuslock.focuslock

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Blocking rules pushed from Flutter as JSON and stored locally (no internet needed).
 *
 * {
 *   "sessionEnd": 1733470000000,          // epoch ms, 0 = no focus session
 *   "sessionApps": ["com.instagram.android"],
 *   "schedules": [{"enabled":true,"days":[1,2,3,4,5],"startMin":540,"endMin":660,
 *                  "apps":["com.facebook.katana"]}],
 *   "strict": true,                        // block Settings/uninstall pages for FocusLock while blocking
 *   "blockReels": true,                    // kick out of Reels/Shorts while blocking
 *   "alwaysApps": ["com.google.android.youtube"],  // blocked all day (kids), except during free time
 *   "freeUntil": 0,                        // epoch ms: parent-granted free time pauses always-block + schedules
 *   "sites": ["youtube.com"]               // domains blocked in browsers while blocking is active
 * }
 */
data class Schedule(val days: Set<Int>, val startMin: Int, val endMin: Int, val apps: Set<String>)

class BlockConfig(
    val sessionEnd: Long,
    val sessionApps: Set<String>,
    val schedules: List<Schedule>,
    val strict: Boolean,
    val blockReels: Boolean,
    val keepAlive: Boolean = true,
    val alwaysApps: Set<String> = emptySet(),
    val freeUntil: Long = 0,
    val sites: Set<String> = emptySet(),
    val blockSettings: Boolean = false,
    val engine: String = "accessibility", // "accessibility" (strongest) or "usage" (Bank-safe)
) {

    fun isFreeTime(now: Long = System.currentTimeMillis()) = freeUntil > now

    /** Apps that must be blocked right now. */
    fun blockedNow(now: Long = System.currentTimeMillis()): Set<String> {
        val result = HashSet<String>()
        if (sessionEnd > now) result.addAll(sessionApps)
        if (isFreeTime(now)) return result // free time pauses always-block and schedules (not a running session)
        result.addAll(alwaysApps)
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val today = mondayBased(cal.get(Calendar.DAY_OF_WEEK))
        val yesterday = if (today == 1) 7 else today - 1
        for (s in schedules) {
            val active = if (s.startMin < s.endMin) {
                today in s.days && nowMin >= s.startMin && nowMin < s.endMin
            } else if (s.startMin > s.endMin) {
                // Overnight schedule, e.g. 23:00 -> 06:00
                (today in s.days && nowMin >= s.startMin) || (yesterday in s.days && nowMin < s.endMin)
            } else false
            if (active) result.addAll(s.apps)
        }
        return result
    }

    /** True while any blocking is in effect (focus session or schedule). */
    fun isBlockingActive(now: Long = System.currentTimeMillis()): Boolean =
        sessionEnd > now || blockedNow(now).isNotEmpty()

    companion object {
        private const val PREFS = "focuslock_native"
        private const val KEY_CONFIG = "config"
        private const val KEY_STATS = "stats"

        private var cachedRaw: String? = null
        private var cached: BlockConfig = empty()

        fun empty() = BlockConfig(0, emptySet(), emptyList(), false, false, false)

        /** Calendar.SUNDAY=1..SATURDAY=7  ->  Monday=1..Sunday=7 */
        fun mondayBased(calendarDow: Int): Int = ((calendarDow + 5) % 7) + 1

        fun save(context: Context, json: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(KEY_CONFIG, json).apply()
        }

        fun load(context: Context): BlockConfig {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_CONFIG, null) ?: return empty()
            if (raw == cachedRaw) return cached
            cached = try { parse(raw) } catch (e: Exception) { empty() }
            cachedRaw = raw
            return cached
        }

        private fun strings(arr: JSONArray?): Set<String> {
            val out = HashSet<String>()
            if (arr == null) return out
            for (i in 0 until arr.length()) out.add(arr.optString(i))
            return out
        }

        private fun parse(raw: String): BlockConfig {
            val o = JSONObject(raw)
            val list = ArrayList<Schedule>()
            val arr = o.optJSONArray("schedules") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val s = arr.getJSONObject(i)
                if (!s.optBoolean("enabled", true)) continue
                val days = HashSet<Int>()
                val d = s.optJSONArray("days") ?: JSONArray()
                for (j in 0 until d.length()) days.add(d.optInt(j))
                list.add(Schedule(days, s.optInt("startMin"), s.optInt("endMin"), strings(s.optJSONArray("apps"))))
            }
            return BlockConfig(
                o.optLong("sessionEnd", 0L),
                strings(o.optJSONArray("sessionApps")),
                list,
                o.optBoolean("strict", false),
                o.optBoolean("blockReels", false),
                o.optBoolean("keepAlive", true),
                strings(o.optJSONArray("alwaysApps")),
                o.optLong("freeUntil", 0L),
                strings(o.optJSONArray("sites")),
                o.optBoolean("blockSettings", false),
                o.optString("engine", "accessibility"),
            )
        }

        // ---------- local block statistics: {"2026-12-06": {"com.instagram.android": 3}} ----------

        private fun dayKey(time: Long = System.currentTimeMillis()): String =
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(time))

        fun recordBlock(context: Context, pkg: String) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val root = try { JSONObject(prefs.getString(KEY_STATS, "{}") ?: "{}") } catch (e: Exception) { JSONObject() }
            val key = dayKey()
            val day = root.optJSONObject(key) ?: JSONObject()
            day.put(pkg, day.optInt(pkg, 0) + 1)
            root.put(key, day)
            // keep only the last 60 days
            val cutoff = dayKey(System.currentTimeMillis() - 60L * 24 * 60 * 60 * 1000)
            val old = ArrayList<String>()
            val keys = root.keys()
            while (keys.hasNext()) { val k = keys.next(); if (k < cutoff) old.add(k) }
            for (k in old) root.remove(k)
            prefs.edit().putString(KEY_STATS, root.toString()).apply()
        }

        fun stats(context: Context): String =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_STATS, "{}") ?: "{}"
    }
}
