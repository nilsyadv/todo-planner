package id.personal.to_do_planner

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StrikethroughSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONException
import org.json.JSONObject

/**
 * "Today" home screen widget.
 *
 * Pure view: Flutter writes the data as JSON under [DATA_KEY] (see
 * lib/features/widget/domain/widget_payload.dart) and this class only lays it
 * out and builds tap URIs. Tapping a checkbox runs Dart code in the
 * background (planner://widget/complete...); other taps open the app.
 */
class TodayWidgetProvider : HomeWidgetProvider() {

    private data class Item(
        val id: String,
        val title: String,
        val time: String,
        val done: Boolean,
        val recurring: Boolean,
        val occurrence: Long,
    )

    private data class State(
        val date: String,
        val label: String,
        val total: Int,
        val done: Int,
        val items: List<Item>,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val state = parse(widgetData.getString(DATA_KEY, null))
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(widgetId, buildViews(context, state))
        }
    }

    /** The data is for one day: redraw when the date or time zone changes. */
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids =
                    manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))
                onUpdate(context, manager, ids)
            }
        }
    }

    private fun parse(raw: String?): State? {
        if (raw.isNullOrEmpty()) return null
        return try {
            val root = JSONObject(raw)
            val array = root.getJSONArray("items")
            val items = ArrayList<Item>()
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                items.add(
                    Item(
                        id = obj.getString("id"),
                        title = obj.getString("title"),
                        time = obj.optString("time", ""),
                        done = obj.optBoolean("done", false),
                        recurring = obj.optBoolean("rec", false),
                        occurrence = obj.optLong("occ", 0L),
                    )
                )
            }
            State(
                date = root.getString("date"),
                label = root.optString("label", ""),
                total = root.optInt("total", 0),
                done = root.optInt("done", 0),
                items = items,
            )
        } catch (e: JSONException) {
            null
        }
    }

    private fun buildViews(context: Context, state: State?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.today_widget)

        views.setOnClickPendingIntent(R.id.widget_add, launch(context, "new"))
        views.setOnClickPendingIntent(R.id.widget_header, launch(context, "open"))

        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val fresh = state != null && state.date == today

        // Hide everything, then show what applies.
        views.setViewVisibility(R.id.widget_empty, View.GONE)
        views.setViewVisibility(R.id.widget_more, View.GONE)
        for (row in ROWS) {
            views.setViewVisibility(row.container, View.GONE)
        }

        if (state == null || !fresh) {
            views.setTextViewText(R.id.widget_subtitle, "")
            views.setTextViewText(
                R.id.widget_empty,
                if (state == null) "Open TODO Planner to set up this widget."
                else "Tap to refresh today's tasks.",
            )
            views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            views.setOnClickPendingIntent(R.id.widget_empty, launch(context, "open"))
            return views
        }

        views.setTextViewText(
            R.id.widget_subtitle,
            if (state.total == 0) state.label
            else "${state.label} · ${state.done} of ${state.total} done",
        )

        if (state.items.isEmpty()) {
            views.setTextViewText(R.id.widget_empty, "Nothing planned for today.")
            views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            return views
        }

        val shown = minOf(state.items.size, ROWS.size)
        for (i in 0 until shown) {
            bindRow(context, views, ROWS[i], state.items[i])
        }

        val hidden = state.total - shown
        if (hidden > 0) {
            views.setTextViewText(R.id.widget_more, "+$hidden more")
            views.setViewVisibility(R.id.widget_more, View.VISIBLE)
            views.setOnClickPendingIntent(R.id.widget_more, launch(context, "open"))
        }
        return views
    }

    private fun bindRow(context: Context, views: RemoteViews, row: Row, item: Item) {
        views.setViewVisibility(row.container, View.VISIBLE)

        views.setImageViewResource(
            row.check,
            if (item.done) R.drawable.ic_check_done else R.drawable.ic_check_open,
        )
        views.setContentDescription(
            row.check,
            (if (item.done) "Mark not done: " else "Mark done: ") + item.title,
        )

        val title = SpannableString(item.title)
        if (item.done) {
            title.setSpan(StrikethroughSpan(), 0, title.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        views.setTextViewText(row.title, title)
        views.setTextColor(
            row.title,
            context.getColor(if (item.done) R.color.widget_text_secondary else R.color.widget_text),
        )

        if (item.time.isEmpty()) {
            views.setViewVisibility(row.time, View.GONE)
        } else {
            views.setTextViewText(row.time, item.time)
            views.setViewVisibility(row.time, View.VISIBLE)
        }

        // Checkbox: handled in Dart without opening the app.
        val completeUri =
            "$SCHEME://$HOST/complete" +
                "?id=${Uri.encode(item.id)}" +
                "&occ=${item.occurrence}" +
                "&rec=${if (item.recurring) 1 else 0}" +
                "&to=${if (item.done) 0 else 1}"
        views.setOnClickPendingIntent(
            row.check,
            HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse(completeUri)),
        )

        // Title: open the task.
        views.setOnClickPendingIntent(
            row.title,
            launch(context, "task?id=${Uri.encode(item.id)}"),
        )
    }

    private fun launch(context: Context, path: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("$SCHEME://$HOST/$path"),
        )

    private class Row(val container: Int, val check: Int, val title: Int, val time: Int)

    companion object {
        private const val DATA_KEY = "today_tasks"
        private const val SCHEME = "planner"
        private const val HOST = "widget"

        private val ROWS =
            listOf(
                Row(R.id.row1, R.id.row1_check, R.id.row1_title, R.id.row1_time),
                Row(R.id.row2, R.id.row2_check, R.id.row2_title, R.id.row2_time),
                Row(R.id.row3, R.id.row3_check, R.id.row3_title, R.id.row3_time),
                Row(R.id.row4, R.id.row4_check, R.id.row4_title, R.id.row4_time),
                Row(R.id.row5, R.id.row5_check, R.id.row5_title, R.id.row5_time),
                Row(R.id.row6, R.id.row6_check, R.id.row6_title, R.id.row6_time),
            )
    }
}
