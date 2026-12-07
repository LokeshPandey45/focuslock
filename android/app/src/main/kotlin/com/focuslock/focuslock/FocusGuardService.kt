package com.focuslock.focuslock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Foreground "Focus Guard": a small ongoing notification that keeps FocusLock's process at foreground
 * priority, so phone cleaners ("close all apps") don't kill the blocker. Runs while blocking is active,
 * or always when "Always-on protection" is enabled.
 */
class FocusGuardService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var usage: UsageBlocker? = null
    private val refresh = object : Runnable {
        override fun run() {
            if (!update()) return
            handler.postDelayed(this, 60_000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createChannel()
        try {
            val n = buildNotification(text())
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTIF_ID, n)
            }
        } catch (e: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }
        handler.removeCallbacks(refresh)
        handler.post(refresh)
        if (BlockConfig.load(this).engine == "usage") {
            if (usage == null) usage = UsageBlocker(this)
            usage?.start()
        } else {
            usage?.stop()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        usage?.stop()
        handler.removeCallbacks(refresh)
        super.onDestroy()
    }

    /** Updates the notification; stops the service when it is no longer needed. */
    private fun update(): Boolean {
        val cfg = BlockConfig.load(this)
        if (!cfg.keepAlive && cfg.engine != "usage" && !cfg.isBlockingActive()) {
            stopForegroundCompat()
            stopSelf()
            return false
        }
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_ID, buildNotification(text()))
        return true
    }

    private fun text(): String {
        val cfg = BlockConfig.load(this)
        val now = System.currentTimeMillis()
        return when {
            cfg.sessionEnd > now -> "Focus session until " + SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(cfg.sessionEnd))
            cfg.isFreeTime(now) -> "Free time until " + SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(cfg.freeUntil))
            cfg.alwaysApps.isNotEmpty() -> "Apps locked – protecting study time"
            cfg.blockedNow(now).isNotEmpty() -> "Schedule active – distracting apps are blocked"
            cfg.engine == "usage" && (!UsageBlocker.hasUsageAccess(this) || !UsageBlocker.hasOverlay(this)) -> "Bank-safe mode needs permissions – tap to fix"
            cfg.engine != "usage" && BlockerAccessibilityService.instance == null -> "Blocker is off – tap to fix"
            else -> "Protecting your focus"
        }
    }

    private fun buildNotification(text: String): Notification {
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(this)
        return b.setContentTitle("FocusLock")
            .setContentText(text)
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .setContentIntent(open)
            .setShowWhen(false)
            .build()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL) == null) {
            val ch = NotificationChannel(CHANNEL, "Focus Guard", NotificationManager.IMPORTANCE_LOW)
            ch.description = "Keeps the app blocker running in the background"
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE)
        else @Suppress("DEPRECATION") stopForeground(true)
    }

    companion object {
        private const val CHANNEL = "focus_guard"
        private const val NOTIF_ID = 4711

        /** Starts the guard if it is needed. Safe to call often and from anywhere. */
        fun ensure(context: Context) {
            val cfg = BlockConfig.load(context)
            if (!cfg.keepAlive && cfg.engine != "usage" && !cfg.isBlockingActive()) return
            try {
                val i = Intent(context, FocusGuardService::class.java)
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i) else context.startService(i)
            } catch (e: Exception) {
                // Android may refuse a background start; the app retries next time it is opened.
            }
        }
    }
}
