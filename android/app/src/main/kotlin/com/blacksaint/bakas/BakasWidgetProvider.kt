package com.blacksaint.bakas

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.res.ResourcesCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.max
import org.json.JSONException
import org.json.JSONObject

/**
 * The home-screen widget: the last weeks of the grid and the streak, plus what is done today when
 * it is wide enough. Everything it shows is worked out in Dart, a month ahead
 * (`home_widget_days.dart`); this only picks today's entry and draws it.
 */
class BakasWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    for (id in appWidgetIds) draw(context, appWidgetManager, id, widgetData)
  }

  override fun onAppWidgetOptionsChanged(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetId: Int,
      newOptions: Bundle,
  ) {
    draw(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))
  }

  private fun draw(
      context: Context,
      manager: AppWidgetManager,
      id: Int,
      data: SharedPreferences,
  ) {
    val shown = read(data)
    val today = shown?.let(::today)
    val options = manager.getAppWidgetOptions(id)
    // Portrait: the narrow width with the tall height.
    val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 250
    val height =
        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 110

    val views = RemoteViews(context.packageName, R.layout.bakas_widget)
    val message =
        when {
          today == null -> shown.text("message") ?: context.getString(R.string.widget_empty)
          else -> shown.text("message")
        }
    val done = today.text("done")
    val wide = width >= WIDE_DP
    if (message != null) {
      views.setViewVisibility(R.id.widget_numbers, View.GONE)
      views.setViewVisibility(R.id.widget_message, View.VISIBLE)
      setPicture(context, views, R.id.widget_message) { night ->
        drawText(context, message, R.font.instrument_serif, 18f, night)
      }
      views.setContentDescription(R.id.widget_message, message)
    } else {
      views.setViewVisibility(R.id.widget_message, View.GONE)
      views.setViewVisibility(R.id.widget_numbers, View.VISIBLE)
      val streak = today.text("streak").orEmpty()
      setPicture(context, views, R.id.widget_streak) { night ->
        drawText(context, streak, R.font.space_mono_bold, 20f, night, digits = true)
      }
      views.setContentDescription(R.id.widget_streak, streak)
      views.setTextViewText(R.id.widget_streak_label, today.text("streakLabel"))
      views.setTextViewText(R.id.widget_done, done)
      views.setViewVisibility(
          R.id.widget_done,
          if (wide && done != null) View.VISIBLE else View.GONE,
      )
    }

    val grid = today.text("grid")
    val gridWidth = width - 2 * PADDING_DP
    // The numbers grow with the phone's text size.
    val metrics = context.resources.displayMetrics
    val numbers =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, NUMBERS_SP, metrics) / metrics.density
    val gridHeight = height - 2 * PADDING_DP - GAP_DP - ceil(numbers).toInt()
    setPicture(context, views, R.id.widget_grid) { night ->
      drawGrid(context, grid, gridWidth, gridHeight, night)
    }

    views.setOnClickPendingIntent(
        android.R.id.background,
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("bakas://today?homeWidget"),
        ),
    )
    manager.updateAppWidget(id, views)
  }

  /** Puts what [draw] draws in [view], following the phone's light or dark theme. */
  private fun setPicture(
      context: Context,
      views: RemoteViews,
      view: Int,
      draw: (night: Boolean) -> Bitmap,
  ) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
      // Both, so it changes with the theme by itself.
      views.setIcon(
          view,
          "setImageIcon",
          Icon.createWithBitmap(draw(false)),
          Icon.createWithBitmap(draw(true)),
      )
    } else {
      val mode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
      views.setImageViewBitmap(view, draw(mode == Configuration.UI_MODE_NIGHT_YES))
    }
  }

  /** The app's colors in the light or dark theme. */
  private fun themed(context: Context, night: Boolean): Context =
      context.createConfigurationContext(
          Configuration(context.resources.configuration).apply {
            uiMode =
                (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                    if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
          }
      )

  /** [text] in one of the app's fonts. [digits] have nothing below the baseline. */
  private fun drawText(
      context: Context,
      text: String,
      font: Int,
      sizeSp: Float,
      night: Boolean,
      digits: Boolean = false,
  ): Bitmap {
    val paint =
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
          typeface = ResourcesCompat.getFont(context, font)
          textSize =
              TypedValue.applyDimension(
                  TypedValue.COMPLEX_UNIT_SP,
                  sizeSp,
                  context.resources.displayMetrics,
              )
          color = themed(context, night).getColor(R.color.widget_ink)
        }
    val bounds = Rect().also { paint.getTextBounds(text, 0, text.length, it) }
    val top = if (digits) -bounds.top.toFloat() else -paint.ascent()
    val height = if (digits) top else top + paint.descent()
    val bitmap =
        Bitmap.createBitmap(
            max(1, ceil(paint.measureText(text)).toInt()),
            max(1, ceil(height).toInt()),
            Bitmap.Config.ARGB_8888,
        )
    bitmap.density = context.resources.displayMetrics.densityDpi
    Canvas(bitmap).drawText(text, 0f, top, paint)
    return bitmap
  }

  private fun read(data: SharedPreferences): JSONObject? =
      try {
        data.getString("grid", null)?.let(::JSONObject)
      } catch (e: JSONException) {
        null
      }

  /** Today's entry, or null when Bakas hasn't been opened for longer than it worked out. */
  private fun today(shown: JSONObject): JSONObject? {
    val iso = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    val days = shown.optJSONArray("days") ?: return null
    return (0 until days.length()).map(days::getJSONObject).firstOrNull {
      it.optString("date") == iso
    }
  }

  private fun JSONObject?.text(key: String): String? =
      this?.takeIf { it.has(key) }?.optString(key)

  /**
   * As many of the last weeks as fit in [widthDp] × [heightDp], today outlined. Without [grid]
   * (signed out, or never opened) every square is empty.
   */
  private fun drawGrid(
      context: Context,
      grid: String?,
      widthDp: Int,
      heightDp: Int,
      night: Boolean,
  ): Bitmap {
    val colors = themed(context, night)
    val density = context.resources.displayMetrics.density
    val width = max(1f, widthDp * density)
    val height = max(1f, heightDp * density)
    val bitmap = Bitmap.createBitmap(width.toInt(), height.toInt(), Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)

    // Today's outline sits just outside its square, so leave it room.
    val outline = 1.5f * density
    val stride = (height - 2 * outline) / (ROWS - 1 + SQUARE)
    val cell = stride * SQUARE
    val squares = grid ?: "0".repeat(MAX_WEEKS * ROWS)
    val weeks = (squares.length + ROWS - 1) / ROWS
    val columns = minOf(weeks, ((width - 2 * outline - cell) / stride).toInt() + 1)
    // Whatever is left over goes between the columns, edge to edge.
    val across = if (columns > 1) (width - 2 * outline - cell) / (columns - 1) else stride
    val radius = cell * 0.25f

    val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    val line =
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
          style = Paint.Style.STROKE
          strokeWidth = outline
        }
    for (index in maxOf(0, (weeks - columns) * ROWS) until squares.length) {
      val left = outline + (index / ROWS - (weeks - columns)) * across
      val top = outline + (index % ROWS) * stride
      val square = squares[index]
      fill.color =
          colors.getColor(
              when (square) {
                '1' -> R.color.widget_glow1
                '2' -> R.color.widget_glow2
                '3' -> R.color.widget_glow3
                '4' -> R.color.widget_glow4
                'f' -> R.color.widget_ice
                else -> R.color.widget_empty_square
              }
          )
      canvas.drawRoundRect(left, top, left + cell, top + cell, radius, radius, fill)
      val isToday = grid != null && index == squares.length - 1
      if (square == 'f' || isToday) {
        line.color = colors.getColor(if (isToday) R.color.widget_ink else R.color.widget_ice_ink)
        // Around today, inside a frozen day.
        val out = if (isToday) outline / 2 else -outline / 2
        canvas.drawRoundRect(
            left - out,
            top - out,
            left + cell + out,
            top + cell + out,
            radius,
            radius,
            line,
        )
      }
    }
    return bitmap
  }

  private companion object {
    const val ROWS = 7
    const val MAX_WEEKS = 26

    /** A square's share of its column's width; the rest is the gap (12 + 3 in the app). */
    const val SQUARE = 0.8f
    const val PADDING_DP = 14
    const val GAP_DP = 8
    const val NUMBERS_SP = 24f
    const val WIDE_DP = 220
  }
}
