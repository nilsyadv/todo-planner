package id.personal.to_do_planner

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Wakes at a schedule boundary (and after reboot, app update, clock or time
 * zone change) and lets [FocusSchedule] start or stop blocking.
 */
class FocusScheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        FocusSchedule.apply(context)
    }
}
