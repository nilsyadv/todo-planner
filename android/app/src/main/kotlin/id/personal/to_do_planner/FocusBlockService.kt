package id.personal.to_do_planner

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings

/**
 * Runs while a focus session is on. Every ~0.6 s it asks [ForegroundTracker]
 * which app is in front and, if that app is on the blocked list (and has no
 * "I need it" pass), covers it with [BlockOverlay]. Stops by itself when the
 * session ends, and the notification says it is running.
 */
class FocusBlockService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var tracker: ForegroundTracker
    private lateinit var overlay: BlockOverlay

    private val tick =
        object : Runnable {
            override fun run() {
                onTick()
                handler.postDelayed(this, 600)
            }
        }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        tracker = ForegroundTracker(this)
        overlay = BlockOverlay(this, ::leaveBlockedApp, ::allowBlockedApp)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!FocusBlockPrefs.isActive(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        startAsForeground()
        handler.removeCallbacks(tick)
        handler.post(tick)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        overlay.hide()
        super.onDestroy()
    }

    private fun onTick() {
        if (!FocusBlockPrefs.isActive(this)) {
            FocusBlockPrefs.stop(this)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return
        }
        tracker.refresh()
        val front = tracker.current
        if (front == null || SafeApps.isSafe(this, front)) {
            overlay.hide()
            return
        }
        val blocked =
            front in FocusBlockPrefs.packages(this) &&
                System.currentTimeMillis() >= FocusBlockPrefs.allowUntil(this, front)
        if (blocked && Settings.canDrawOverlays(this)) {
            overlay.show(front, labelOf(front), FocusBlockPrefs.endAt(this))
        } else {
            overlay.hide()
        }
    }

    private fun labelOf(pkg: String): String =
        try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0))
                .toString()
        } catch (e: PackageManager.NameNotFoundException) {
            pkg
        }

    /** "Back to my task": bring this app (the Pomodoro / clock) to the front. */
    private fun leaveBlockedApp() {
        overlay.hide()
        val intent =
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        try {
            startActivity(intent)
        } catch (e: Exception) {
            // Falls back to the home screen.
            startActivity(
                Intent(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_HOME)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    /** "I need it" after the wait: a few minutes of access, and it is counted. */
    private fun allowBlockedApp(pkg: String) {
        FocusBlockPrefs.allow(
            this,
            pkg,
            System.currentTimeMillis() + BlockOverlay.ALLOW_MINUTES * 60_000L,
        )
        FocusBlockPrefs.countBypass(this)
        overlay.hide()
    }

    private fun startAsForeground() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Focus mode", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val open =
            PendingIntent.getActivity(
                this,
                0,
                Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                Notification.Builder(this, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(this)
        val notification =
            builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Focus mode is on")
                .setContentText("Distracting apps are blocked. Tap to open TODO Planner.")
                .setContentIntent(open)
                .setOngoing(true)
                .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    companion object {
        private const val CHANNEL = "focus_block"
        private const val NOTIFICATION_ID = 7431
    }
}
