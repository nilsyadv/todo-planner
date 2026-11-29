package id.personal.to_do_planner

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * During a focus session, removes notifications of the blocked apps (when the
 * person turned that on). Needs "Notification access". It reads nothing: it
 * only looks at which app posted a notification, never at its content.
 */
class FocusNotificationListener : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        silence(sbn)
    }

    override fun onListenerConnected() {
        // What is already waiting when the session starts.
        try {
            activeNotifications?.forEach { silence(it) }
        } catch (e: Exception) {
            // not ready yet
        }
    }

    private fun silence(sbn: StatusBarNotification) {
        if (!FocusBlockPrefs.isActive(this) || !FocusBlockPrefs.silence(this)) return
        if (sbn.packageName !in FocusBlockPrefs.packages(this)) return
        if (SafeApps.isSafe(this, sbn.packageName)) return
        cancelNotification(sbn.key)
    }
}
