package id.personal.to_do_planner

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * The "Stay focused" screen: a full-screen window drawn over the blocked app
 * (needs "Display over other apps"). Built from plain views, so it appears at
 * once and needs no Flutter engine.
 *
 * "Back to my task" leaves; "I need it" waits [WAIT_SECONDS] seconds, then
 * offers [ALLOW_MINUTES] minutes of access.
 */
class BlockOverlay(
    private val context: Context,
    private val onBack: () -> Unit,
    private val onAllow: (String) -> Unit,
) {
    private val wm = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val handler = Handler(Looper.getMainLooper())
    private var root: View? = null
    private var shownFor: String? = null
    private var timeLeft: TextView? = null
    private var endAt: Long = 0L

    val isShowing: Boolean get() = root != null

    fun show(pkg: String, label: String, endAt: Long) {
        if (shownFor == pkg && root != null) {
            this.endAt = endAt
            updateTimeLeft()
            return
        }
        hide()
        this.endAt = endAt
        val view = build(pkg, label)
        val type =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
        val lp =
            WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.MATCH_PARENT,
                    type,
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                        WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                        WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                    PixelFormat.OPAQUE,
                )
                .apply {
                    gravity = Gravity.CENTER
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        layoutInDisplayCutoutMode =
                            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                    }
                }
        try {
            wm.addView(view, lp)
            root = view
            shownFor = pkg
            updateTimeLeft()
            handler.postDelayed(clock, 1000)
        } catch (e: Exception) {
            // No overlay permission (any more): nothing to show.
            root = null
            shownFor = null
        }
    }

    fun hide() {
        handler.removeCallbacksAndMessages(null)
        root?.let {
            try {
                wm.removeView(it)
            } catch (e: Exception) {
                // already gone
            }
        }
        root = null
        shownFor = null
        timeLeft = null
    }

    private val clock =
        object : Runnable {
            override fun run() {
                updateTimeLeft()
                handler.postDelayed(this, 1000)
            }
        }

    private fun updateTimeLeft() {
        val t = timeLeft ?: return
        if (endAt <= 0L) {
            t.text = ""
            return
        }
        val left = (endAt - System.currentTimeMillis()) / 1000
        t.text =
            if (left <= 0) ""
            else "%d:%02d left in this focus session".format(left / 60, left % 60)
    }

    private fun dp(v: Int) = (v * context.resources.displayMetrics.density).toInt()

    private fun build(pkg: String, label: String): View {
        val column =
            LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setBackgroundColor(Color.parseColor("#FF101820"))
                setPadding(dp(32), dp(32), dp(32), dp(32))
            }

        fun text(s: String, size: Float, color: String, bold: Boolean = false) =
            TextView(context).apply {
                this.text = s
                textSize = size
                setTextColor(Color.parseColor(color))
                gravity = Gravity.CENTER
                if (bold) setTypeface(typeface, Typeface.BOLD)
            }

        column.addView(text("Stay focused", 14f, "#FF80CBC4", bold = true))
        column.addView(
            text("$label is blocked", 26f, "#FFFFFFFF", bold = true).apply {
                setPadding(0, dp(8), 0, dp(8))
            }
        )
        column.addView(
            text(
                "Focus mode is on. Finish what you started first.",
                16f,
                "#CCFFFFFF",
            )
        )
        timeLeft =
            text("", 14f, "#99FFFFFF").apply { setPadding(0, dp(12), 0, dp(24)) }
        column.addView(timeLeft)

        fun button(s: String, filled: Boolean): Button =
            Button(context).apply {
                text = s
                isAllCaps = false
                textSize = 16f
                setTextColor(Color.parseColor(if (filled) "#FF101820" else "#FFFFFFFF"))
                background =
                    GradientDrawable().apply {
                        cornerRadius = dp(24).toFloat()
                        if (filled) setColor(Color.parseColor("#FF80CBC4"))
                        else {
                            setColor(Color.TRANSPARENT)
                            setStroke(dp(1), Color.parseColor("#66FFFFFF"))
                        }
                    }
                setPadding(dp(24), dp(12), dp(24), dp(12))
            }

        val params =
            LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                )
                .apply { setMargins(0, dp(6), 0, dp(6)) }

        val back = button("Back to my task", filled = true)
        back.setOnClickListener { onBack() }
        column.addView(back, params)

        val need = button("I need it", filled = false)
        need.setOnClickListener {
            need.isEnabled = false
            var left = WAIT_SECONDS
            val tick =
                object : Runnable {
                    override fun run() {
                        if (root == null) return
                        if (left > 0) {
                            need.text = "Wait $left s…"
                            left--
                            handler.postDelayed(this, 1000)
                        } else {
                            need.text = "Open $label for $ALLOW_MINUTES minutes"
                            need.isEnabled = true
                            need.setOnClickListener { onAllow(pkg) }
                        }
                    }
                }
            handler.post(tick)
        }
        column.addView(need, params)
        return column
    }

    companion object {
        const val WAIT_SECONDS = 15
        const val ALLOW_MINUTES = 5
    }
}
