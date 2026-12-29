package com.follow.clash.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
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
            appWidgetManager.updateAppWidget(id, buildViews(context, widthOf(context, id)))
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
            buildViews(context, newOptions.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)),
        )
    }

    companion object {
        private const val PREFS = "innout_widget"
        private val DEFAULT_PRIMARY = 0xFFA855F7.toInt()
        private const val SMALL_MAX_WIDTH_DP = 160
        // Root padding that lines the block up with the two icons below it:
        // phone launchers inset the host box far less than the tablet one.
        private const val PHONE_INSET_H_DP = 3.4f
        private const val PHONE_INSET_V_DP = 8.6f
        private const val TABLET_INSET_H_DP = 15f
        private const val TABLET_INSET_V_DP = 12f
        private const val TILE_GAP_DP = 6
        private const val WIDE_FRAME_MIN_TILE_DP = 120
        private val FLOOR_DARK = 0xFF1F1E1E.toInt()
        private val FLOOR_LIGHT = 0xFFF7F7FA.toInt()

        private fun widthOf(context: Context, id: Int): Int =
            AppWidgetManager.getInstance(context)
                .getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, InNOutWidgetProvider::class.java),
            )
            if (ids.isEmpty()) {
                return
            }
            for (id in ids) {
                manager.updateAppWidget(id, buildViews(context, widthOf(context, id)))
            }
        }

        fun buildViews(context: Context, widthDp: Int = 0): RemoteViews {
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
            // The block under the tiles is sized to the icon footprint. Phone
            // launchers (OPPO) hand the widget a box that nearly fills the
            // cells; the tablet launcher insets it much more, so the root
            // padding follows the screen class.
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
            views.setInt(
                R.id.widget_floor,
                "setColorFilter",
                if (night) FLOOR_DARK else FLOOR_LIGHT,
            )
            bindTile(
                views,
                R.id.tailscale_tile_bg,
                R.id.tailscale_icon,
                if (small) 0 else R.id.tailscale_label,
                tailscale,
                tileColor,
                primaryDark,
                night,
            )
            // The tunnel frame marks Tailscale riding the VPN/mihomo channel.
            // The wide one (116dp) only fits a tile at least that wide; a 2x1
            // tablet tile (~100dp) gets the square frame around the nine-dot
            // icon, which is what the 2x1 design shows.
            val tileDp = (widthDp - 2 * insetHdp - TILE_GAP_DP) / 2
            val wideFrame =
                !small && (widthDp <= 0 || tileDp >= WIDE_FRAME_MIN_TILE_DP)
            val frameId = if (wideFrame) R.id.tailscale_tunnel_frame_wide
            else R.id.tailscale_tunnel_frame
            val otherFrameId = if (wideFrame) R.id.tailscale_tunnel_frame
            else R.id.tailscale_tunnel_frame_wide
            views.setViewVisibility(otherFrameId, View.GONE)
            if (tailscaleViaProxy) {
                views.setViewVisibility(frameId, View.VISIBLE)
                // Dark: the frame takes the widget's own near-black; light: white.
                val frameInk = if (night) 0xFF1F1E1E.toInt() else 0xFFFFFFFF.toInt()
                views.setInt(frameId, "setColorFilter", frameInk)
            } else {
                views.setViewVisibility(frameId, View.GONE)
            }
            // Both channels on: the gap between the two accent tiles disappears,
            // so the widget reads as one continuous VPN channel.
            if (tailscaleViaProxy && tailscale && vpn) {
                views.setViewVisibility(R.id.widget_merged_bg, View.VISIBLE)
                views.setInt(R.id.widget_merged_bg, "setColorFilter", tileColor)
            } else {
                views.setViewVisibility(R.id.widget_merged_bg, View.GONE)
            }
            bindTile(
                views,
                R.id.vpn_tile_bg,
                R.id.vpn_icon,
                if (small) 0 else R.id.vpn_label,
                vpn,
                tileColor,
                primaryDark,
                night,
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

        private fun bindTile(
            views: RemoteViews,
            bgId: Int,
            iconId: Int,
            labelId: Int,
            on: Boolean,
            primary: Int,
            primaryDark: Int,
            night: Boolean,
        ) {
            // The icon follows the label: white on the filled tile, black on
            // the transparent one.
            // Light mode inks with the deep accent; dark mode stays white.
            val ink = if (night) 0xFFFFFFFF.toInt() else primaryDark
            views.setInt(iconId, "setColorFilter", ink)
            if (labelId != 0) {
                views.setTextColor(labelId, ink)
            }
            if (on) {
                views.setViewVisibility(bgId, View.VISIBLE)
                views.setInt(bgId, "setColorFilter", primary)
            } else {
                views.setViewVisibility(bgId, View.GONE)
            }
        }
    }
}
