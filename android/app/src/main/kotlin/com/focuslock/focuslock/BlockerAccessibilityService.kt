package com.focuslock.focuslock

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Watches which app is in the foreground and sends the user away from blocked apps.
 * Works without internet. Rules come from [BlockConfig].
 */
class BlockerAccessibilityService : AccessibilityService() {

    private val handler = Handler(Looper.getMainLooper())
    private var lastBlockedPkg: String? = null
    private var lastBlockedAt = 0L
    private var lastReelsCheck = 0L

    private val settingsPackages = setOf(
        "com.android.settings",
        "com.samsung.android.settings",
        "com.coloros.settings",
        "com.oplus.settings",
        "com.android.settings.intelligence",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.miui.securitycenter",
    )

    // Packages where we try to detect Reels / Shorts screens.
    private val reelsPackages = setOf(
        "com.instagram.android",
        "com.google.android.youtube",
        "com.facebook.katana",
    )
    // Browser address bars: package -> view ids of the URL field
    private val browserUrlIds = mapOf(
        "com.android.chrome" to listOf("com.android.chrome:id/url_bar"),
        "com.chrome.beta" to listOf("com.chrome.beta:id/url_bar"),
        "com.microsoft.emmx" to listOf("com.microsoft.emmx:id/url_bar"),
        "com.brave.browser" to listOf("com.brave.browser:id/url_bar"),
        "com.sec.android.app.sbrowser" to listOf("com.sec.android.app.sbrowser:id/location_bar_edit_text"),
        "org.mozilla.firefox" to listOf("org.mozilla.firefox:id/mozac_browser_toolbar_url_view"),
        "com.opera.browser" to listOf("com.opera.browser:id/url_field"),
        "com.opera.mini.native" to listOf("com.opera.mini.native:id/url_field"),
        "com.mi.globalbrowser" to listOf("com.mi.globalbrowser:id/url"),
        "com.heytap.browser" to listOf("com.heytap.browser:id/url_bar"),
        "com.vivo.browser" to listOf("com.vivo.browser:id/url_bar"),
    )
    private var lastSiteCheck = 0L

    private val reelsIdHints = listOf("clips_viewer", "clips_video", "reel_viewer", "reel_recycler",
        "reel_player", "reels_", "shorts")

    private var lastGuardCheck = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        FocusGuardService.ensure(this)
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    override fun onInterrupt() {}

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return

        val config = BlockConfig.load(this)
        if (config.engine == "usage") return // Bank-safe mode handles blocking
        val now = System.currentTimeMillis()
        if (now - lastGuardCheck > 5 * 60_000) {
            lastGuardCheck = now
            FocusGuardService.ensure(this)
        }
        val blocked = config.blockedNow(now)
        val active = config.sessionEnd > now || blocked.isNotEmpty()
        if (!active) return

        // 1) The whole app is blocked
        if (pkg in blocked) {
            if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
                event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
                blockApp(pkg)
            }
            return
        }

        // 1b) Blocked websites inside a browser
        if (config.sites.isNotEmpty() && pkg in browserUrlIds && now - lastSiteCheck > 600) {
            lastSiteCheck = now
            val site = blockedSiteOpen(pkg, config.sites)
            if (site != null) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                blockApp("site:$site")
                return
            }
        }

        // 1c) Parent locked the whole phone Settings app (child profiles)
        if (config.blockSettings && pkg in settingsPackages) {
            blockApp(pkg)
            return
        }

        // 2) Strict mode: don't allow turning FocusLock off / uninstalling while blocking
        if (config.strict && pkg in settingsPackages) {
            if (windowMentionsFocusLock()) {
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
            return
        }

        // 3) Reels / Shorts only (app itself allowed, e.g. for DMs)
        if (config.blockReels && pkg in reelsPackages && now - lastReelsCheck > 700) {
            lastReelsCheck = now
            if (isOnReelsScreen()) {
                BlockConfig.recordBlock(this, "$pkg#reels")
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
        }
    }

    private fun blockApp(pkg: String) {
        val now = System.currentTimeMillis()
        if (pkg == lastBlockedPkg && now - lastBlockedAt < 1500) return
        lastBlockedPkg = pkg
        lastBlockedAt = now

        BlockConfig.recordBlock(this, pkg)
        performGlobalAction(GLOBAL_ACTION_HOME)
        handler.postDelayed({
            try {
                val intent = Intent(this, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    putExtra(MainActivity.EXTRA_BLOCKED_PACKAGE, pkg)
                }
                startActivity(intent)
            } catch (e: Exception) {
                // If the OS refuses to open our screen, the user is still sent home.
            }
        }, 250)
    }

    private fun blockedSiteOpen(pkg: String, sites: Set<String>): String? {
        val root = rootInActiveWindow ?: return null
        val ids = browserUrlIds[pkg] ?: return null
        for (id in ids) {
            val nodes = try { root.findAccessibilityNodeInfosByViewId(id) } catch (e: Exception) { null } ?: continue
            for (n in nodes) {
                val url = n.text?.toString()?.lowercase() ?: continue
                val host = url.removePrefix("https://").removePrefix("http://").substringBefore('/').removePrefix("www.").removePrefix("m.")
                for (s in sites) {
                    if (host == s || host.endsWith(".$s") || (host.isEmpty() && url.contains(s))) return s
                }
            }
        }
        return null
    }

    private fun windowMentionsFocusLock(): Boolean {
        val root = rootInActiveWindow ?: return false
        return try {
            root.findAccessibilityNodeInfosByText("FocusLock")?.isNotEmpty() == true
        } catch (e: Exception) {
            false
        }
    }

    private fun isOnReelsScreen(): Boolean {
        val root = rootInActiveWindow ?: return false
        var visited = 0
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.addLast(root)
        while (stack.isNotEmpty() && visited < 400) {
            val node = stack.removeLast()
            visited++
            val id = node.viewIdResourceName?.lowercase()
            if (id != null && reelsIdHints.any { id.contains(it) } && node.isVisibleToUser) return true
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { stack.addLast(it) }
            }
        }
        return false
    }

    companion object {
        var instance: BlockerAccessibilityService? = null
    }
}
