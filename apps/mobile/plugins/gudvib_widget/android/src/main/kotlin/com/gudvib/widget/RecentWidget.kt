package com.gudvib.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * The latest conversations and three shortcuts. It shows names and counts, never
 * the text of a message, and only what the application handed over.
 */
class RecentWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = draw(context, manager, id)

    companion object {
        const val STORE = "gudvib_widget"
        const val CONTENT = "content"

        private val ROWS = intArrayOf(R.id.row1, R.id.row2, R.id.row3, R.id.row4, R.id.row5, R.id.row6)
        private val NAMES = intArrayOf(R.id.name1, R.id.name2, R.id.name3, R.id.name4, R.id.name5, R.id.name6)
        private val COUNTS = intArrayOf(R.id.count1, R.id.count2, R.id.count3, R.id.count4, R.id.count5, R.id.count6)

        fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            manager.getAppWidgetIds(ComponentName(context, RecentWidget::class.java))
                .forEach { draw(context, manager, it) }
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val saved = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .getString(CONTENT, null)
            val content = try {
                JSONObject(saved ?: "{}")
            } catch (error: Exception) {
                JSONObject()
            }
            val views = RemoteViews(context.packageName, R.layout.gudvib_widget)
            // Height of the widget, less its margins, title and buttons.
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 180)
            val room = ((height - 92) / 30).coerceIn(1, ROWS.size)

            val title = content.optString("title", "GudVib")
            views.setTextViewText(R.id.title, title)
            views.setViewVisibility(R.id.title, if (title.isEmpty()) View.GONE else View.VISIBLE)

            val chats = content.optJSONArray("chats")
            val shown = minOf(chats?.length() ?: 0, room)
            for (i in ROWS.indices) {
                views.setViewVisibility(ROWS[i], if (i < shown) View.VISIBLE else View.GONE)
                if (i >= shown) continue
                val chat = chats!!.getJSONObject(i)
                val unread = chat.optInt("unread")
                views.setTextViewText(NAMES[i], chat.optString("name"))
                views.setTextViewText(COUNTS[i], if (unread > 0) unread.toString() else "")
                views.setOnClickPendingIntent(ROWS[i], open(context, "chat", chat.optString("id")))
            }
            views.setTextViewText(R.id.note, content.optString("note", "GudVib"))
            views.setViewVisibility(R.id.note, if (shown == 0) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.gap, if (shown == 0) View.GONE else View.VISIBLE)

            val actions = content.optJSONObject("actions")
            views.setViewVisibility(R.id.actions, if (actions == null) View.GONE else View.VISIBLE)
            for ((name, button) in listOf(
                "message" to R.id.message,
                "status" to R.id.status,
                "call" to R.id.call,
            )) {
                views.setTextViewText(button, actions?.optString(name) ?: "")
                views.setOnClickPendingIntent(button, open(context, "open", name))
            }
            val app = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (app != null) {
                views.setOnClickPendingIntent(
                    R.id.root,
                    PendingIntent.getActivity(context, 0, app, PendingIntent.FLAG_IMMUTABLE),
                )
            }
            manager.updateAppWidget(id, views)
        }

        // The same door as the shortcuts of the launcher.
        private fun open(context: Context, key: String, value: String): PendingIntent {
            val intent = Intent(Intent.ACTION_VIEW)
                .setClassName(context, "com.gudvib.app.ShareActivity")
                .setData(Uri.parse("gudvib-widget://$key/${Uri.encode(value)}"))
                .putExtra(key, value)
            return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
        }
    }
}
