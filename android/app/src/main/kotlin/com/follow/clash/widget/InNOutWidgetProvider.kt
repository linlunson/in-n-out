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
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.follow.clash.MainActivity
import com.follow.clash.R
import kotlin.math.abs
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
        // Root padding that lines the block with the launcher's icon span:
        // phone launchers hand the widget a box that nearly fills the cell,
        // the tablet launcher insets it much more.
        private const val PHONE_INSET_H_DP = 3.4f
        private const val PHONE_INSET_V_DP = 8.6f
        private const val TABLET_INSET_H_DP = 15f
        // The tablet launcher draws its icon row below the widget box centre,
        // so the top inset carries the measured 8.2dp gap.
        private const val TABLET_INSET_V_DP = 9.4f
        private const val TABLET_INSET_TOP_DP = 17.6f
        private const val TABLET_INSET_BOTTOM_DP = 1.2f
        // Launcher icon metrics (icon size, gap between columns) in dp: the
        // blocks line up with the icon columns through these.
        private const val PHONE_ICON_DP = 59.2f
        private const val PHONE_ICON_GAP_DP = 23.8f
        private const val TABLET_ICON_DP = 71.2f
        private const val TABLET_ICON_GAP_DP = 64f
        // The layout keeps a 6dp margin between the tiles; content is centred
        // in them, so this is where the two groups naturally sit.
        private const val NATURAL_GAP_DP = 6f
        // Frame-to-block margin of the tunnel ring (= the phone 2x1 value).
        private const val RING_INSET_DP = 9.4f
        private const val SHORT_LABEL = "Tail"
        private val FLOOR_DARK = 0xFF1F1E1E.toInt()
        private val FLOOR_LIGHT = 0xFFF7F7FA.toInt()

        private fun Bundle.widthDp(): Int =
            getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)

        private fun Bundle.heightDp(): Int =
            getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)

        private class Block(
            val left: Float,
            val top: Float,
            val right: Float,
            val bottom: Float,
            val color: Int,
        )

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
            val widgetLowerOffset = prefs.getBoolean("widgetLowerOffset", false)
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
            val floor = if (night) FLOOR_DARK else FLOOR_LIGHT
            val density = context.resources.displayMetrics.density
            val phone =
                context.resources.configuration.smallestScreenWidthDp < 600
            val insetHdp = if (phone) PHONE_INSET_H_DP else TABLET_INSET_H_DP
            val insetTop = when {
                phone -> PHONE_INSET_V_DP
                widgetLowerOffset -> TABLET_INSET_TOP_DP
                else -> TABLET_INSET_V_DP
            }
            val insetBottom = when {
                phone -> PHONE_INSET_V_DP
                widgetLowerOffset -> TABLET_INSET_BOTTOM_DP
                else -> TABLET_INSET_V_DP
            }
            val iconDp = if (phone) PHONE_ICON_DP else TABLET_ICON_DP
            val gapDp = if (phone) PHONE_ICON_GAP_DP else TABLET_ICON_GAP_DP
            val contentW = widthDp * density - 2 * insetHdp * density
            val contentH = heightDp * density - (insetTop + insetBottom) * density
            // Two icon columns take the icon-only row on every device class.
            val cells = if (widthDp > 0) {
                ((contentW / density + gapDp) / (iconDp + gapDp))
                    .roundToInt()
                    .coerceIn(2, 4)
            } else {
                0
            }
            val small = cells == 2
            val layout = if (small) R.layout.innout_widget_small
            else R.layout.innout_widget_wide
            val views = RemoteViews(context.packageName, layout)
            views.setViewPadding(
                R.id.widget_root,
                (insetHdp * density).roundToInt(),
                (insetTop * density).roundToInt(),
                (insetHdp * density).roundToInt(),
                (insetBottom * density).roundToInt(),
            )
            paintInk(views, R.id.tailscale_icon, if (small) 0 else R.id.tailscale_label, primaryDark, night)
            paintInk(views, R.id.vpn_icon, if (small) 0 else R.id.vpn_label, primaryDark, night)
            val geometry = widthDp > 0 && heightDp > 0
            if (!geometry) {
                // No size from the host: plain colour blocks, centred content.
                views.setViewVisibility(R.id.widget_merged_bg, View.GONE)
                views.setViewVisibility(R.id.tailscale_tile_bg, View.VISIBLE)
                views.setViewVisibility(R.id.vpn_tile_bg, View.VISIBLE)
                views.setInt(R.id.tailscale_tile_bg, "setColorFilter", if (tailscale) tileColor else floor)
                views.setInt(R.id.vpn_tile_bg, "setColorFilter", if (vpn) tileColor else floor)
                return views
            }
            val colGapPx = gapDp * density
            val naturalGapPx = NATURAL_GAP_DP * density
            val naturalCenter = (contentW - naturalGapPx) / 4f
            val radius = context.resources.getDimension(R.dimen.widget_radius)
            // A tunnel ring only makes sense while the VPN itself is up.
            val tunnel = tailscaleViaProxy && tailscale && vpn
            val blocks = ArrayList<Block>()
            var shiftTs = 0f
            var shiftVpn = 0f
            var ringW = 0f
            var ringH = 0f
            var ringRadius = 0f
            // The ring's line is heavier on the tunnel state; it thickens
            // inwards so the margin to the block edge stays put.
            val ringStroke = (if (phone) 4f else 6f) * density
            if (!small) {
                // Wide layouts carry the Tailscale label; drop to "Tail" when
                // the full name does not fit its block.
                val margin = context.resources.getDimension(R.dimen.widget_label_margin)
                val iconPx = context.resources.getDimension(R.dimen.widget_icon)
                // The 3x1 block is too narrow for the full name.
                var label = if (cells == 3) SHORT_LABEL
                    else context.getString(R.string.widget_tailscale)
                var labelW = measureText(context, label)
                if (tunnel) {
                    // The frame keeps the phone 2x1's margin to the block on
                    // every size: sides and top/bottom alike.
                    val inset = RING_INSET_DP * density
                    ringH = contentH - 2f * inset
                    val centered = 2f * (naturalCenter - inset)
                    if (centered < iconPx + margin + labelW + 8f * density) {
                        label = SHORT_LABEL
                        labelW = measureText(context, label)
                    }
                    ringW = centered
                    if (vpn) {
                        blocks.add(Block(0f, 0f, contentW, contentH, tileColor))
                    } else {
                        val half = (contentW - naturalGapPx) / 2f
                        blocks.add(Block(0f, 0f, half, contentH, tileColor))
                        blocks.add(Block(contentW - half, 0f, contentW, contentH, floor))
                    }
                } else {
                    // Equal halves whose gap is the launcher's icon column gap;
                    // each group centres in its own block.
                    val w = (contentW - colGapPx) / 2f
                    if (iconPx + margin + labelW > w - 8f * density) {
                        label = SHORT_LABEL
                    }
                    blocks.add(Block(0f, 0f, w, contentH, if (tailscale) tileColor else floor))
                    blocks.add(Block(contentW - w, 0f, contentW, contentH, if (vpn) tileColor else floor))
                    shiftTs = w / 2f - naturalCenter
                    shiftVpn = naturalCenter - w / 2f
                }
                views.setTextViewText(R.id.tailscale_label, label)
            } else {
                // Icon-only row.
                val inset = RING_INSET_DP * density
                ringH = contentH - 2f * inset
                if (tunnel) {
                    ringW = 2f * (naturalCenter - inset)
                }
                if (tunnel && vpn) {
                    blocks.add(Block(0f, 0f, contentW, contentH, tileColor))
                } else {
                    val w = (contentW - colGapPx) / 2f
                    blocks.add(Block(0f, 0f, w, contentH, if (tailscale) tileColor else floor))
                    blocks.add(Block(contentW - w, 0f, contentW, contentH, if (vpn) tileColor else floor))
                    if (!tunnel) {
                        shiftTs = w / 2f - naturalCenter
                        shiftVpn = naturalCenter - w / 2f
                    }
                }
            }
            val ringCx = naturalCenter + shiftTs
            if (ringW > 0f) {
                // Concentric corners: the ring's radius shrinks by the same
                // margin its straight sides keep from the block edge.
                ringRadius = maxOf(0f, radius - (ringCx - ringW / 2f))
            }
            val bitmap = drawBlocks(
                contentW.roundToInt(),
                contentH.roundToInt(),
                radius,
                blocks,
                ringCx,
                contentH / 2f,
                ringW,
                ringH,
                ringRadius,
                ringStroke,
            )
            views.setViewVisibility(R.id.tailscale_tile_bg, View.GONE)
            views.setViewVisibility(R.id.vpn_tile_bg, View.GONE)
            if (bitmap != null) {
                views.setViewVisibility(R.id.widget_merged_bg, View.VISIBLE)
                views.setImageViewBitmap(R.id.widget_merged_bg, bitmap)
            } else {
                views.setViewVisibility(R.id.widget_merged_bg, View.GONE)
            }
            shiftContent(views, R.id.tailscale_tile, shiftTs)
            shiftContent(views, R.id.vpn_tile, shiftVpn)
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

        private fun paintInk(
            views: RemoteViews,
            iconId: Int,
            labelId: Int,
            primaryDark: Int,
            night: Boolean,
        ) {
            // Light mode inks with the deep accent; dark mode stays white.
            val ink = if (night) 0xFFFFFFFF.toInt() else primaryDark
            views.setInt(iconId, "setColorFilter", ink)
            if (labelId != 0) {
                views.setTextColor(labelId, ink)
            }
        }

        /// Slides the content of a tile by [shiftPx] through padding: a centred
        /// child moves by half the padding difference.
        private fun shiftContent(views: RemoteViews, tileId: Int, shiftPx: Float) {
            if (abs(shiftPx) < 0.5f) {
                views.setViewPadding(tileId, 0, 0, 0, 0)
                return
            }
            val pad = (abs(shiftPx) * 2f).roundToInt()
            views.setViewPadding(
                tileId,
                if (shiftPx > 0) pad else 0,
                0,
                if (shiftPx < 0) pad else 0,
                0,
            )
        }

        /// Width of a label at the wide layout's label text style.
        private fun measureText(context: Context, text: String): Float {
            val paint = Paint().apply {
                typeface = Typeface.DEFAULT_BOLD
                textSize = context.resources.getDimension(R.dimen.widget_label_size)
            }
            return paint.measureText(text)
        }

        private fun drawBlocks(
            width: Int,
            height: Int,
            radius: Float,
            blocks: List<Block>,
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
            for (block in blocks) {
                paint.color = block.color
                canvas.drawRoundRect(
                    block.left, block.top, block.right, block.bottom,
                    radius, radius, paint,
                )
            }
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
    }
}
