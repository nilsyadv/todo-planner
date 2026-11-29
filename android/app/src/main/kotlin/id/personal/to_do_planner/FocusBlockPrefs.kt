package id.personal.to_do_planner

import android.content.Context
import android.content.SharedPreferences

/**
 * What the focus blocker needs to know, kept in its own SharedPreferences
 * file so the service (which may outlive the Flutter engine) can read it.
 * Flutter writes it through [FocusBlockBridge] when a focus session starts.
 */
object FocusBlockPrefs {
    private const val FILE = "focus_block"

    private fun prefs(c: Context): SharedPreferences =
        c.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    /** True while a session is on and has not run out. */
    fun isActive(c: Context): Boolean {
        val p = prefs(c)
        if (!p.getBoolean("active", false)) return false
        val end = p.getLong("endAt", 0L)
        return end == 0L || end > System.currentTimeMillis()
    }

    fun packages(c: Context): Set<String> =
        prefs(c).getStringSet("packages", emptySet()) ?: emptySet()

    fun silence(c: Context): Boolean = prefs(c).getBoolean("silence", false)

    /** 0 = no end time (until stopped). */
    fun endAt(c: Context): Long = prefs(c).getLong("endAt", 0L)

    fun start(c: Context, packages: Set<String>, endAt: Long, silence: Boolean) {
        val e = prefs(c).edit()
        // Temporary "I need it" permissions belong to one session only.
        for (k in prefs(c).all.keys) if (k.startsWith("allow.")) e.remove(k)
        e.putBoolean("active", true)
            .putStringSet("packages", packages)
            .putLong("endAt", endAt)
            .putBoolean("silence", silence)
            .apply()
    }

    fun stop(c: Context) {
        prefs(c).edit().putBoolean("active", false).apply()
    }

    fun allowUntil(c: Context, pkg: String): Long = prefs(c).getLong("allow.$pkg", 0L)

    fun allow(c: Context, pkg: String, until: Long) {
        prefs(c).edit().putLong("allow.$pkg", until).apply()
    }

    /** How many times "I need it" was used (all time). */
    fun bypassCount(c: Context): Int = prefs(c).getInt("bypassCount", 0)

    fun countBypass(c: Context) {
        prefs(c).edit().putInt("bypassCount", bypassCount(c) + 1).apply()
    }
}
