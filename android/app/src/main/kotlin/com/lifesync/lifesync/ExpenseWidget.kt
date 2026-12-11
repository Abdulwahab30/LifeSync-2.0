package com.lifesync.lifesync

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home-screen widget. One row tall: "+" (Add expense) and a 7-day bar chart
 * (opens the app). Two+ rows tall: also today/month totals and the latest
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
            val options = mgr.getAppWidgetOptions(id)
            val big = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) >= 100
            // Portrait width in dp; 0 until the launcher reports it.
            val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 330
            val v = RemoteViews(ctx.packageName, if (big) R.layout.widget_large else R.layout.widget_small)

            v.setOnClickPendingIntent(R.id.add, open(ctx, "lifesync://add", 0))
            v.setOnClickPendingIntent(R.id.chart, open(ctx, "lifesync://home", 1))
            val week = data.optJSONArray("week") ?: JSONArray()
            val days = LongArray(7) { week.optLong(it) }
            val empty = days.all { it == 0L }
            v.setTextViewText(
                R.id.week_label,
                when {
                    empty -> "No spending yet"
                    widthDp < 280 -> "7 days"
                    else -> "Last 7 days"
                },
            )
            v.setTextViewText(R.id.week_total, data.optString("weekTotal", ""))
            // Chart width = widget - padding 2x10 - "+" 50 - gap 8 - tile padding 2x10.
            v.setImageViewBitmap(R.id.bars, bars(ctx, days, widthDp - 98))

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

        /** 7 bars, oldest first, 4dp apart, 18dp tall; today in lime. */
        private fun bars(ctx: Context, days: LongArray, widthDp: Int): Bitmap {
            val d = ctx.resources.displayMetrics.density
            val w = (widthDp.coerceAtLeast(60) * d).toInt()
            val h = (18 * d).toInt()
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val gap = 4 * d
            val bw = (w - gap * 6) / 7
            val max = days.maxOrNull()?.takeIf { it > 0 }
            days.forEachIndexed { i, v ->
                // 3dp stub for empty days; otherwise scaled to the week's biggest day.
                val bh = if (max == null || v == 0L) 3 * d else maxOf(3 * d, h * v.toFloat() / max)
                paint.color = when {
                    max == null -> 0xFF3B3E37.toInt()
                    i == 6 -> 0xFFC5E063.toInt()
                    else -> 0xFF62665C.toInt()
                }
                val x = i * (bw + gap)
                canvas.drawRoundRect(RectF(x, h - bh, x + bw, h.toFloat()), 2 * d, 2 * d, paint)
            }
            return bmp
        }

        private fun open(ctx: Context, link: String, code: Int): PendingIntent = PendingIntent.getActivity(
            ctx, code,
            Intent(Intent.ACTION_VIEW, Uri.parse(link), ctx, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
