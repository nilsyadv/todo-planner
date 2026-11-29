package id.personal.to_do_planner

import android.appwidget.AppWidgetManager
import android.content.Context
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import android.content.SharedPreferences

/**
 * "Quick add" home screen widget: one tap opens the new-task page.
 *
 * It shows no data, so there is nothing for Flutter to push. The tap uses the
 * same `planner://widget/new` address as the plus button of the Today widget,
 * which the app already handles.
 */
class QuickAddWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.quick_add_widget)
            views.setOnClickPendingIntent(
                R.id.quick_add_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("planner://widget/new"),
                ),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
