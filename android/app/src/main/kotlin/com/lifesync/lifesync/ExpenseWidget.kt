package com.lifesync.lifesync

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
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home-screen widget. One row tall: "+" and category chips (tap = Add expense
 * with that category). Two+ rows tall: also today/month totals and the latest
 * expenses. The app pushes the data as JSON through [save].
 */
class ExpenseWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(ctx, mgr, it) }
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) {
        render(ctx, mgr, id)
    }

    companion object {
        private val chips = intArrayOf(R.id.cat0, R.id.cat1, R.id.cat2, R.id.cat3)
        private val recents = intArrayOf(R.id.recent0, R.id.recent1, R.id.recent2)

        private fun prefs(ctx: Context) = ctx.getSharedPreferences("lifesync_widget", Context.MODE_PRIVATE)

        fun save(ctx: Context, json: String) {
            prefs(ctx).edit().putString("data", json).apply()
            val mgr = AppWidgetManager.getInstance(ctx)
            mgr.getAppWidgetIds(ComponentName(ctx, ExpenseWidget::class.java)).forEach { render(ctx, mgr, it) }
        }

        private fun render(ctx: Context, mgr: AppWidgetManager, id: Int) {
            val data = JSONObject(prefs(ctx).getString("data", null) ?: "{}")
            // ponytail: one size switch at 100dp; Android 12 size-mapped RemoteViews if more sizes are wanted.
            val big = mgr.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) >= 100
            val v = RemoteViews(ctx.packageName, if (big) R.layout.widget_large else R.layout.widget_small)

            v.setOnClickPendingIntent(R.id.add, open(ctx, "lifesync://add", 0))
            val cats = data.optJSONArray("cats") ?: JSONArray()
            chips.forEachIndexed { i, chip ->
                val c = cats.optJSONObject(i)
                if (c == null) {
                    v.setViewVisibility(chip, View.GONE)
                } else {
                    v.setViewVisibility(chip, View.VISIBLE)
                    v.setTextViewText(chip, c.optString("name"))
                    v.setOnClickPendingIntent(chip, open(ctx, "lifesync://add?category=" + Uri.encode(c.optString("id")), i + 1))
                }
            }

            if (big) {
                v.setTextViewText(R.id.today, data.optString("today", "–"))
                v.setTextViewText(R.id.month, data.optString("month", "–"))
                v.setOnClickPendingIntent(R.id.summary, open(ctx, "lifesync://home", 9))
                val list = data.optJSONArray("recent") ?: JSONArray()
                recents.forEachIndexed { i, row ->
                    val text = list.optString(i, "")
                    v.setViewVisibility(row, if (text.isEmpty()) View.GONE else View.VISIBLE)
                    v.setTextViewText(row, text)
                }
                v.setViewVisibility(R.id.empty, if (list.length() == 0) View.VISIBLE else View.GONE)
            }
            mgr.updateAppWidget(id, v)
        }

        private fun open(ctx: Context, link: String, code: Int): PendingIntent = PendingIntent.getActivity(
            ctx, code,
            Intent(Intent.ACTION_VIEW, Uri.parse(link), ctx, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
