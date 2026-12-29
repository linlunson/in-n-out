package com.follow.clash.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Typeface
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.follow.clash.MainActivity
import com.follow.clash.R
import kotlin.math.roundToInt

class InNOutWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(id)
            appWidgetManager.updateAppWidget(
                id,
                buildViews(context, options.widthDp(), options.heightDp()),
            )
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        appWidgetManager.updateAppWidget(
            appWidgetId,
            buildViews(context, newOptions.widthDp(), newOptions.heightDp()),
        )
    }

    companion object {
        private const val PREFS = "innout_widget"
        private val DEFAULT_PRIMARY = 0xFFA855F7.toInt()
        private const val SMALL_MAX_WIDTH_DP = 160
        // Root padding that lines the block up with the icons below it: phone
        // launchers hand the widget a box that nearly fills the cell, the
        // tablet launcher insets it much more.
        private const val PHONE_INSET_H_DP = 3.4f
        private const val PHONE_INSET_V_DP = 8.6f
        private const val TABLET_INSET_H_DP = 15f
        private const val TABLET_INSET_V_DP = 12f
        private const val TILE_GAP_DP = 6f
        private val FLOOR_DARK = 0xFF1F1E1E.toInt()
        private val FLOOR_LIGHT = 0xFFF7F7FA.toInt()

        private fun Bundle.widthDp(): Int =
            getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)

        private fun Bundle.heightDp(): Int =
            getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, InNOutWidgetProvider::class.java),
            )
            if (ids.isEmpty()) {
                return
            }
            for (id in ids) {
                val options = manager.getAppWidgetOptions(id)
                manager.updateAppWidget(
                    id,
                    buildViews(context, options.widthDp(), options.heightDp()),
                )
            }
        }

        fun buildViews(context: Context, widthDp: Int = 0, heightDp: Int = 0): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val vpn = prefs.getBoolean("vpn", false)
            val tailscale = prefs.getBoolean("tailscale", false)
            val tailscaleViaProxy = prefs.getBoolean("tailscaleViaProxy", false)
            val theme = prefs.getString("theme", "auto") ?: "auto"
            val night = when (theme) {
                "dark" -> true
                "light" -> false
                else -> (context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK) ==
                    Configuration.UI_MODE_NIGHT_YES
            }
            // Light and dark accents are the same seed at tone 80 / 40.
            val primary = prefs.getInt("primary", DEFAULT_PRIMARY)
            val primaryDark = prefs.getInt("primaryDark", DEFAULT_PRIMARY)
            val tileColor = if (night) primaryDark else primary
            val small = widthDp > 0 && widthDp < SMALL_MAX_WIDTH_DP
            val layout = if (small) R.layout.innout_widget_small
            else R.layout.innout_widget_wide
            val views = RemoteViews(context.packageName, layout)
            val density = context.resources.displayMetrics.density
            val phone =
                context.resources.configuration.smallestScreenWidthDp < 600
            val insetHdp = if (phone) PHONE_INSET_H_DP else TABLET_INSET_H_DP
            val insetVdp = if (phone) PHONE_INSET_V_DP else TABLET_INSET_V_DP
            views.setViewPadding(
                R.id.widget_root,
                (insetHdp * density).roundToInt(),
                (insetVdp * density).roundToInt(),
                (insetHdp * density).roundToInt(),
                (insetVdp * density).roundToInt(),
            )
            // Geometry of the content block in px, for the cut-out below.
            val geometry = widthDp > 0 && heightDp > 0
            val contentW = widthDp * density - 2 * insetHdp * density
            val contentH = heightDp * density - 2 * insetVdp * density
            val tileW = (contentW - TILE_GAP_DP * density) / 2f
            val tileH = contentH
            val radiusPx = 16f * density
            // Tailscale riding the tunnel: the old frame's ring is cut through
            // the accent block, so the wallpaper shows through the outline
            // itself while the inside stays accent. 2x1 (icon only) gets a
            // square around the nine dots; the wide rows wrap the icon and its
            // label.
            val cut = tailscaleViaProxy && tailscale && geometry
            val merged = tailscaleViaProxy && tailscale && vpn
            val ringStroke = 2f * density
            val groupW = 18f * density + 6f * density + labelWidthPx(context, density)
            val ringW = if (small) 40f * density else groupW + 20f * density
            val ringH = (if (small) 40f else 36f) * density
            val ringRadius = (if (small) 10f else 12f) * density
            val ringCx = tileW / 2f
            val ringCy = tileH / 2f

            if (merged) {
                val bmp = if (geometry) {
                    blockBitmap(
                        contentW.roundToInt(), contentH.roundToInt(), tileColor,
                        radiusPx, ringCx, ringCy, ringW, ringH, ringRadius,
                            ringStroke,
                    )
                } else {
                    null
                }
                if (bmp != null) {
                    views.setImageViewBitmap(R.id.widget_merged_bg, bmp)
                } else {
                    views.setInt(R.id.widget_merged_bg, "setColorFilter", tileColor)
                }
                views.setViewVisibility(R.id.widget_merged_bg, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_merged_bg, View.GONE)
            }
            val tileBmp = if (cut && !merged) {
                blockBitmap(
                    tileW.roundToInt(), tileH.roundToInt(), tileColor,
                    radiusPx, ringCx, ringCy, ringW, ringH, ringRadius, ringStroke,
                )
            } else {
                null
            }
            bindTile(
                views,
                R.id.tailscale_tile_bg,
                R.id.tailscale_icon,
                if (small) 0 else R.id.tailscale_label,
                tailscale,
                tileColor,
                primaryDark,
                night,
                bitmap = tileBmp,
                hideBg = merged,
            )
            bindTile(
                views,
                R.id.vpn_tile_bg,
                R.id.vpn_icon,
                if (small) 0 else R.id.vpn_label,
                vpn,
                tileColor,
                primaryDark,
                night,
                hideBg = merged,
            )
            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            return views
        }

        /// Width of the Tailscale label at the wide layout's 12sp bold, used
        /// to size the tunnel ring around the icon and its text.
        private fun labelWidthPx(context: Context, density: Float): Float {
            val paint = Paint().apply {
                typeface = Typeface.DEFAULT_BOLD
                textSize = TypedValue.applyDimension(
                    TypedValue.COMPLEX_UNIT_SP,
                    12f,
                    context.resources.displayMetrics,
                )
            }
            return paint.measureText(context.getString(R.string.widget_tailscale))
        }

        private fun blockBitmap(
            width: Int,
            height: Int,
            color: Int,
            radius: Float,
            ringCx: Float,
            ringCy: Float,
            ringW: Float,
            ringH: Float,
            ringRadius: Float,
            ringStroke: Float,
        ): Bitmap? {
            if (width <= 0 || height <= 0) {
                return null
            }
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            paint.color = color
            canvas.drawRoundRect(
                0f, 0f, width.toFloat(), height.toFloat(), radius, radius, paint,
            )
            if (ringW > 0f && ringH > 0f) {
                // Even-odd: the band between the outer and inner rounded rects
                // is cleared, leaving a hollow outline that shows the wallpaper.
                val path = Path().apply {
                    fillType = Path.FillType.EVEN_ODD
                    val left = ringCx - ringW / 2f
                    val top = ringCy - ringH / 2f
                    val right = ringCx + ringW / 2f
                    val bottom = ringCy + ringH / 2f
                    addRoundRect(RectF(left, top, right, bottom), ringRadius, ringRadius, Path.Direction.CW)
                    val innerRadius = maxOf(0f, ringRadius - ringStroke)
                    addRoundRect(
                        RectF(
                            left + ringStroke, top + ringStroke,
                            right - ringStroke, bottom - ringStroke,
                        ),
                        innerRadius,
                        innerRadius,
                        Path.Direction.CW,
                    )
                }
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR)
                canvas.drawPath(path, paint)
            }
            return bitmap
        }

        private fun bindTile(
            views: RemoteViews,
            bgId: Int,
            iconId: Int,
            labelId: Int,
            on: Boolean,
            primary: Int,
            primaryDark: Int,
            night: Boolean,
            bitmap: Bitmap? = null,
            hideBg: Boolean = false,
        ) {
            // The icon follows the label: white on the filled tile, black on
            // the transparent one.
            // Light mode inks with the deep accent; dark mode stays white.
            val ink = if (night) 0xFFFFFFFF.toInt() else primaryDark
            views.setInt(iconId, "setColorFilter", ink)
            if (labelId != 0) {
                views.setTextColor(labelId, ink)
            }
            // The tile always carries a block: accent when on, the quiet floor
            // tone when off. Nothing sits between the two tiles, so a gap shows
            // the wallpaper as-is.
            when {
                hideBg -> views.setViewVisibility(bgId, View.GONE)
                bitmap != null -> {
                    views.setImageViewBitmap(bgId, bitmap)
                    views.setViewVisibility(bgId, View.VISIBLE)
                }
                else -> {
                    views.setViewVisibility(bgId, View.VISIBLE)
                    views.setInt(
                        bgId,
                        "setColorFilter",
                        if (on) primary else if (night) FLOOR_DARK else FLOOR_LIGHT,
                    )
                }
            }
        }
    }
}
