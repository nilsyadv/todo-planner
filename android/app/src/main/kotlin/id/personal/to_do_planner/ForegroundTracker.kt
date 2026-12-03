package id.personal.to_do_planner

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context

/**
 * Which app is on screen. Android has no direct call for this, so it follows
 * the usage event stream: an app "resumed" is in front until it is "paused" or
 * "stopped". Needs the Usage access permission.
 *
 * Event ids are written as numbers because the named constants only exist on
 * newer Android versions: 1 = resumed, 2 = paused, 23 = stopped.
 */
class ForegroundTracker(context: Context) {
    private val usage =
        context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager

    /** The package in front, or null when unknown. */
    var current: String? = null
        private set

    // First look goes back two hours to learn what is already open.
    private var since = System.currentTimeMillis() - 2L * 60 * 60 * 1000

    fun refresh() {
        val now = System.currentTimeMillis()
        try {
            val events = usage.queryEvents(since, now)
            val e = UsageEvents.Event()
            while (events.hasNextEvent()) {
                events.getNextEvent(e)
                when (e.eventType) {
                    1 -> current = e.packageName
                    2, 23 -> if (current == e.packageName) current = null
                }
            }
            // A little overlap, so a late-delivered event is not missed;
            // replaying events leaves the same final state.
            since = now - 2000
        } catch (e: SecurityException) {
            // Usage access was switched off: nothing can be blocked.
        }
    }
}
