package id.personal.to_do_planner

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.telecom.TelecomManager

/**
 * Apps that are never blocked, whatever the list says: this app, the home
 * screen, the phone / dialer, settings and system UI. A person must always be
 * able to leave the blocker, call for help and change a setting.
 */
object SafeApps {
    private val fixed =
        setOf(
            "android",
            "com.android.settings",
            "com.android.systemui",
            "com.android.phone",
            "com.android.server.telecom",
            "com.android.emergency",
            "com.android.permissioncontroller",
            "com.google.android.permissioncontroller",
            "com.android.packageinstaller",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.samsung.android.app.telephonyui",
            "com.samsung.android.incallui",
        )

    fun isSafe(c: Context, pkg: String): Boolean {
        if (pkg == c.packageName || pkg in fixed) return true
        if (pkg in launchers(c)) return true
        return try {
            (c.getSystemService(Context.TELECOM_SERVICE) as TelecomManager)
                .defaultDialerPackage == pkg
        } catch (e: Exception) {
            false
        }
    }

    private fun launchers(c: Context): Set<String> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        return c.packageManager
            .queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
            .map { it.activityInfo.packageName }
            .toSet()
    }
}
