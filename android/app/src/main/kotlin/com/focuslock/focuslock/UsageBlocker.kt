package com.focuslock.focuslock

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings

/**
 * "Bank-safe" blocking engine. Uses Usage Access to see which app is in front and
 * "Display over other apps" to show the block screen. No Accessibility service is needed,
 * so banking apps that refuse to run next to accessibility apps (e.g. ICICI iMobile) keep working.
 * Runs inside [FocusGuardService].
 */
class UsageBlocker(private val context: Context) {

    private val handler = Handler(Looper.getMainLooper())
    private var running = false
    private var lastForeground: String? = null
    private var lastEventTime = 0L
    private var lastBlockedAt = 0L
    private var lastBlockedPkg: String? = null

    private val settingsPackages = setOf(
        "com.android.settings", "com.samsung.android.settings", "com.coloros.settings", "com.oplus.settings",
        "com.android.settings.intelligence", "com.google.android.packageinstaller", "com.android.packageinstaller",
        "com.miui.securitycenter",
    )

    private val tick = object : Runnable {
        override fun run() {
            if (!running) return
            try {
                check()
            } catch (e: Exception) {
                // never crash the guard service
            }
            handler.postDelayed(this, 700)
        }
    }

    fun start() {
        if (running) return
        running = true
        handler.post(tick)
    }

    fun stop() {
        running = false
        handler.removeCallbacks(tick)
    }

    private fun check() {
        val cfg = BlockConfig.load(context)
        if (cfg.engine != "usage" || !hasUsageAccess(context)) return
        val now = System.currentTimeMillis()
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(now - 10_000, now)
        val e = UsageEvents.Event()
        @Suppress("DEPRECATION")
        val foreground = UsageEvents.Event.MOVE_TO_FOREGROUND
        var newest: String? = null
        var newestTime = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            if (e.eventType == foreground && e.timeStamp >= newestTime) {
                newest = e.packageName
                newestTime = e.timeStamp
            }
        }
        if (newest != null) lastForeground = newest
        val pkg = lastForeground ?: return
        if (pkg == context.packageName) return
        val blocked = cfg.blockedNow(now)
        if (blocked.isEmpty() && cfg.sessionEnd <= now) return
        val shouldBlock = pkg in blocked || (cfg.blockSettings && pkg in settingsPackages)
        if (!shouldBlock) return
        // only once per foreground event (and not in a loop while our screen opens)
        if (newestTime != 0L && newestTime == lastEventTime) return
        if (pkg == lastBlockedPkg && now - lastBlockedAt < 1500) return
        lastEventTime = newestTime
        lastBlockedPkg = pkg
        lastBlockedAt = now
        block(context, pkg, handler)
    }

    companion object {
        fun hasUsageAccess(context: Context): Boolean {
            val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            @Suppress("DEPRECATION")
            val mode = if (Build.VERSION.SDK_INT >= 29) {
                ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            } else {
                ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            }
            return mode == AppOpsManager.MODE_ALLOWED
        }

        fun hasOverlay(context: Context): Boolean =
            Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(context)

        /** Sends the user home and opens FocusLock's block screen. Shared by both engines. */
        fun block(context: Context, pkg: String, handler: Handler) {
            BlockConfig.recordBlock(context, pkg)
            try {
                val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(home)
            } catch (e: Exception) {
            }
            handler.postDelayed({
                try {
                    val i = Intent(context, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                        putExtra(MainActivity.EXTRA_BLOCKED_PACKAGE, pkg)
                    }
                    context.startActivity(i)
                } catch (e: Exception) {
                }
            }, 250)
        }
    }
}

/** Restarts the guard after a reboot or an app update (needed by the Bank-safe engine). */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        FocusGuardService.ensure(context)
    }
}
