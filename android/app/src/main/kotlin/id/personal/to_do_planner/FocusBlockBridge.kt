package id.personal.to_do_planner

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Channel `planner/focus_block`: what Flutter may ask of the focus blocker.
 * Flutter passes the blocked list at `start`; the service does the rest.
 */
object FocusBlockBridge {
    fun register(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, "planner/focus_block").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(status(context))
                    "openSettings" -> {
                        openSettings(context, call.argument<String>("kind") ?: "")
                        result.success(null)
                    }
                    "installedApps" -> result.success(installedApps(context))
                    "appIcon" -> result.success(appIcon(context, call.argument<String>("package") ?: ""))
                    "start" -> {
                        val packages = call.argument<List<String>>("packages") ?: emptyList()
                        val endAt = (call.argument<Number>("endAtMs") ?: 0).toLong()
                        val silence = call.argument<Boolean>("silence") ?: false
                        val s = status(context)
                        if (s["usageAccess"] != true || s["overlay"] != true) {
                            result.error("permissions", "Usage access and display over other apps are needed.", null)
                        } else {
                            FocusBlockPrefs.start(context, packages.toSet(), endAt, silence)
                            val intent = Intent(context, FocusBlockService::class.java)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                context.startForegroundService(intent)
                            } else {
                                context.startService(intent)
                            }
                            result.success(true)
                        }
                    }
                    "stop" -> {
                        FocusBlockPrefs.stop(context)
                        context.stopService(Intent(context, FocusBlockService::class.java))
                        // Inside a scheduled window blocking carries on.
                        FocusSchedule.apply(context)
                        result.success(null)
                    }
                    "setSchedules" -> {
                        FocusBlockPrefs.saveSchedules(
                            context,
                            call.argument<String>("schedules") ?: "[]",
                            call.argument<Boolean>("enabled") ?: false,
                            (call.argument<List<String>>("packages") ?: emptyList()).toSet(),
                            call.argument<Boolean>("silence") ?: false,
                        )
                        FocusSchedule.apply(context)
                        result.success(null)
                    }
                    "bypassCount" -> result.success(FocusBlockPrefs.bypassCount(context))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        }
    }

    /** Usage access and display-over-apps: the two a block needs. */
    fun hasPermissions(c: Context): Boolean {
        val s = status(c)
        return s["usageAccess"] == true && s["overlay"] == true
    }

    private fun status(c: Context): Map<String, Boolean> {
        val ops = c.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
            else @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        val listeners = Settings.Secure.getString(c.contentResolver, "enabled_notification_listeners") ?: ""
        val power = c.getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf(
            "usageAccess" to (mode == AppOpsManager.MODE_ALLOWED),
            "overlay" to Settings.canDrawOverlays(c),
            "notificationAccess" to listeners.contains(c.packageName),
            "batteryExempt" to power.isIgnoringBatteryOptimizations(c.packageName),
            "active" to FocusBlockPrefs.isActive(c),
        )
    }

    private fun openSettings(c: Context, kind: String) {
        val intent =
            when (kind) {
                "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                "overlay" ->
                    Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${c.packageName}"))
                "notification" -> Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                "battery" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                else -> return
            }
        c.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    /** Apps that have a launcher icon, minus the ones that can never be blocked. */
    private fun installedApps(c: Context): List<Map<String, String>> {
        val pm = c.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(intent, 0)
            .map { it.activityInfo.packageName to it.loadLabel(pm).toString() }
            .distinctBy { it.first }
            .filter { !SafeApps.isSafe(c, it.first) }
            .sortedBy { it.second.lowercase() }
            .map { mapOf("package" to it.first, "label" to it.second) }
    }

    private fun appIcon(c: Context, pkg: String): ByteArray? =
        try {
            val drawable = c.packageManager.getApplicationIcon(pkg)
            val size = 96
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            drawable.setBounds(0, 0, size, size)
            drawable.draw(Canvas(bitmap))
            ByteArrayOutputStream().use {
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                it.toByteArray()
            }
        } catch (e: PackageManager.NameNotFoundException) {
            null
        }
}
