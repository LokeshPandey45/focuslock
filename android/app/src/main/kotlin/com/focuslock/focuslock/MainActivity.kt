package com.focuslock.focuslock

import android.Manifest
import android.content.ComponentName
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var pendingPick: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(true)
                "isAccessibilityEnabled" -> result.success(isServiceEnabled())
                "openAccessibilitySettings" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(true)
                }
                "saveConfig" -> {
                    val json = call.argument<String>("json") ?: "{}"
                    BlockConfig.save(applicationContext, json)
                    FocusGuardService.ensure(applicationContext)
                    result.success(true)
                }
                "getHealth" -> result.success(health())
                "pickBackupText" -> {
                    pendingPick?.success(null)
                    pendingPick = result
                    try {
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        startActivityForResult(i, PICK_BACKUP)
                    } catch (e: Exception) {
                        pendingPick = null
                        result.success(null)
                    }
                }
                "requestIgnoreBattery" -> {
                    try {
                        val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                        i.data = Uri.parse("package:$packageName")
                        startActivity(i)
                    } catch (e: Exception) {
                        openAppDetails()
                    }
                    result.success(true)
                }
                "openAutostart" -> result.success(openAutostart())
                "openUsageAccess" -> {
                    openSettings(Settings.ACTION_USAGE_ACCESS_SETTINGS, withPackage = false)
                    result.success(true)
                }
                "openOverlay" -> {
                    openSettings(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, withPackage = true)
                    result.success(true)
                }
                "openAppSettings" -> {
                    openAppDetails()
                    result.success(true)
                }
                "requestNotifications" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 11)
                    }
                    result.success(true)
                }
                "getBlockStats" -> result.success(BlockConfig.stats(applicationContext))
                "getPendingBlock" -> {
                    val p = pendingBlock
                    pendingBlock = null
                    result.success(p)
                }
                "getInstalledApps" -> {
                    Thread {
                        val apps = try { loadInstalledApps() } catch (e: Exception) { emptyList() }
                        mainHandler.post { result.success(apps) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
        handleIntent(intent)
        FocusGuardService.ensure(applicationContext)
    }

    private fun health(): Map<String, Any?> {
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        val notifOk = Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        return mapOf(
            "enabled" to isServiceEnabled(),
            "running" to (BlockerAccessibilityService.instance != null),
            "batteryUnrestricted" to pm.isIgnoringBatteryOptimizations(packageName),
            "notificationsAllowed" to notifOk,
            "manufacturer" to Build.MANUFACTURER.lowercase(),
            "usageAccess" to UsageBlocker.hasUsageAccess(this),
            "overlay" to UsageBlocker.hasOverlay(this),
        )
    }

    private fun openSettings(action: String, withPackage: Boolean) {
        try {
            val i = Intent(action)
            if (withPackage) i.data = Uri.parse("package:$packageName")
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
        } catch (e: Exception) {
            openAppDetails()
        }
    }

    private fun openAppDetails() {
        try {
            val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
        } catch (e: Exception) {}
    }

    /** Opens the phone maker's autostart / background screen. Returns false if only app details opened. */
    private fun openAutostart(): Boolean {
        val candidates = listOf(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            ComponentName("com.oplus.safecenter", "com.oplus.safecenter.permission.startup.StartupAppListActivity"),
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
            ComponentName("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            ComponentName("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
            ComponentName("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            ComponentName("com.asus.mobilemanager", "com.asus.mobilemanager.MainActivity"),
        )
        for (c in candidates) {
            try {
                val i = Intent().setComponent(c).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (packageManager.resolveActivity(i, 0) != null) {
                    startActivity(i)
                    return true
                }
            } catch (e: Exception) {}
        }
        openAppDetails()
        return false
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_BACKUP) return
        val r = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            r.success(null)
            return
        }
        Thread {
            val text = try {
                contentResolver.openInputStream(uri)?.use { it.bufferedReader().readText() }
            } catch (e: Exception) {
                null
            }
            mainHandler.post { r.success(text) }
        }.start()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        val pkg = intent?.getStringExtra(EXTRA_BLOCKED_PACKAGE) ?: return
        intent.removeExtra(EXTRA_BLOCKED_PACKAGE)
        pendingBlock = pkg
        channel?.invokeMethod("onBlocked", pkg)
    }

    private fun isServiceEnabled(): Boolean {
        val expected = ComponentName(this, BlockerAccessibilityService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            ?: return false
        return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
    }

    private fun loadInstalledApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val seen = HashSet<String>()
        val out = ArrayList<Map<String, Any?>>()
        for (ri in pm.queryIntentActivities(launcher, 0)) {
            val pkg = ri.activityInfo.packageName
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm)?.toString() ?: pkg
            val icon = try { drawableToPng(ri.loadIcon(pm)) } catch (e: Exception) { null }
            out.add(mapOf("package" to pkg, "name" to label, "icon" to icon))
        }
        out.sortBy { (it["name"] as String).lowercase() }
        return out
    }

    private fun drawableToPng(d: Drawable): ByteArray {
        val size = 96
        val bmp: Bitmap = if (d is BitmapDrawable && d.bitmap != null) {
            Bitmap.createScaledBitmap(d.bitmap, size, size, true)
        } else {
            val b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = Canvas(b)
            d.setBounds(0, 0, size, size)
            d.draw(c)
            b
        }
        val stream = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, stream)
        return stream.toByteArray()
    }

    companion object {
        const val CHANNEL = "focuslock/blocker"
        const val PICK_BACKUP = 9001
        const val EXTRA_BLOCKED_PACKAGE = "blocked_package"
        var pendingBlock: String? = null
    }
}
