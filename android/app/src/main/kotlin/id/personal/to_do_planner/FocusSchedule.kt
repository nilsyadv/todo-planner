package id.personal.to_do_planner

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar
import org.json.JSONArray

/**
 * Repeating "block from 9 to 5 on weekdays" windows. Flutter hands over the
 * list ([FocusBlockPrefs.saveSchedules]); this arms one exact alarm for the
 * next start or end, and [apply] starts or stops blocking when it fires, so it
 * works with the app closed and after a reboot.
 *
 * The rules mirror `lib/features/focus_blocking/domain/block_schedule.dart`
 * (which has the tests): a window STARTS on the ticked weekdays; when the end
 * is not after the start it runs past midnight.
 */
object FocusSchedule {
    const val ACTION = "id.personal.to_do_planner.FOCUS_SCHEDULE"
    private const val REQUEST = 7432
    private const val MINUTE = 60_000L

    class Window(val days: Int, val start: Int, val end: Int) {
        val overnight: Boolean get() = end <= start

        fun startsOn(dayIndex: Int): Boolean = days and (1 shl dayIndex) != 0
    }

    /** Monday = 0 ... Sunday = 6. */
    private fun dayIndex(cal: Calendar): Int = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7

    private fun at(base: Calendar, dayOffset: Int, minutes: Int): Long {
        val c = base.clone() as Calendar
        c.add(Calendar.DAY_OF_YEAR, dayOffset)
        c.set(Calendar.HOUR_OF_DAY, minutes / 60)
        c.set(Calendar.MINUTE, minutes % 60)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }

    fun parse(json: String): List<Window> {
        val out = ArrayList<Window>()
        try {
            val arr = JSONArray(json)
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                if (!o.optBoolean("enabled", true)) continue
                val start = o.optInt("start", -1)
                val end = o.optInt("end", -1)
                if (start !in 0..1439 || end !in 0..1439 || start == end) continue
                val days = o.optInt("days", 0) and 0x7F
                if (days != 0) out.add(Window(days, start, end))
            }
        } catch (e: Exception) {
            // unreadable: no windows
        }
        return out
    }

    /** End (epoch ms) of the latest window that is active at [nowMs], or null. */
    fun activeEnd(windows: List<Window>, nowMs: Long): Long? {
        val now = Calendar.getInstance().apply { timeInMillis = nowMs }
        val m = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val today = dayIndex(now)
        val yesterday = (today + 6) % 7
        var best: Long? = null
        for (w in windows) {
            val end: Long? =
                if (!w.overnight) {
                    if (w.startsOn(today) && m >= w.start && m < w.end) at(now, 0, w.end) else null
                } else if (w.startsOn(today) && m >= w.start) {
                    at(now, 1, w.end)
                } else if (w.startsOn(yesterday) && m < w.end) {
                    at(now, 0, w.end)
                } else null
            if (end != null && (best == null || end > best)) best = end
        }
        return best
    }

    /** The next moment (epoch ms) a window starts or ends after [nowMs], or null. */
    fun nextBoundary(windows: List<Window>, nowMs: Long): Long? {
        val now = Calendar.getInstance().apply { timeInMillis = nowMs }
        var best: Long? = null
        // From yesterday (an overnight window ending this morning) to next week.
        for (offset in -1..8) {
            val day = now.clone() as Calendar
            day.add(Calendar.DAY_OF_YEAR, offset)
            val idx = dayIndex(day)
            for (w in windows) {
                if (!w.startsOn(idx)) continue
                val start = at(now, offset, w.start)
                val end = at(now, if (w.overnight) offset + 1 else offset, w.end)
                for (t in longArrayOf(start, end)) {
                    if (t > nowMs && (best == null || t < best)) best = t
                }
            }
        }
        return best
    }

    /**
     * Brings blocking in line with the schedule right now, then arms the alarm
     * for the next change. Safe to call any time (alarm, boot, settings).
     */
    fun apply(context: Context) {
        val now = System.currentTimeMillis()
        val windows =
            if (FocusBlockPrefs.scheduleEnabled(context)) parse(FocusBlockPrefs.schedulesJson(context))
            else emptyList()
        val end = activeEnd(windows, now)
        val packages = FocusBlockPrefs.scheduledPackages(context)

        if (end != null && packages.isNotEmpty() && FocusBlockBridge.hasPermissions(context)) {
            val active = FocusBlockPrefs.isActive(context)
            val manualEnd = FocusBlockPrefs.endAt(context)
            val manualCovers =
                active &&
                    FocusBlockPrefs.source(context) == "manual" &&
                    (manualEnd == 0L || manualEnd >= end)
            // The same window already running: leave its state alone (it holds
            // the "I need it" passes) and only make sure the service is up.
            val sameWindow =
                active && FocusBlockPrefs.source(context) == "schedule" && manualEnd == end
            if (!manualCovers) {
                if (!sameWindow) {
                    FocusBlockPrefs.start(
                        context,
                        packages,
                        end,
                        FocusBlockPrefs.scheduledSilence(context),
                        "schedule",
                    )
                }
                startService(context)
            }
        } else if (FocusBlockPrefs.isActive(context) && FocusBlockPrefs.source(context) == "schedule") {
            FocusBlockPrefs.stop(context)
            context.stopService(Intent(context, FocusBlockService::class.java))
        }
        arm(context, nextBoundary(windows, now))
    }

    private fun startService(context: Context) {
        val intent = Intent(context, FocusBlockService::class.java)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (e: Exception) {
            // Not allowed to start from here (rare): the next alarm or app
            // start tries again.
        }
    }

    private fun arm(context: Context, atMs: Long?) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent =
            PendingIntent.getBroadcast(
                context,
                REQUEST,
                Intent(context, FocusScheduleReceiver::class.java).setAction(ACTION),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        alarms.cancel(intent)
        if (atMs == null) return
        // A moment after the boundary, so "now" is inside the new state.
        val when_ = atMs + 500
        val exact =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        try {
            if (exact) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, when_, intent)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, when_, intent)
            }
        } catch (e: SecurityException) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, when_, intent)
        }
    }
}
