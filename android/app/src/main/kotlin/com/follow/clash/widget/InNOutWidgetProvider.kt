package com.follow.clash.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.widget.RemoteViews
import com.follow.clash.MainActivity
import com.follow.clash.R

class InNOutWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val views = buildViews(context)
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }

    companion object {
        private const val PREFS = "innout_widget"
        private val DEFAULT_PRIMARY = 0xFFA855F7.toInt()

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, InNOutWidgetProvider::class.java),
            )
            if (ids.isEmpty()) {
                return
            }
            val views = buildViews(context)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val vpn = prefs.getBoolean("vpn", false)
            val tailscale = prefs.getBoolean("tailscale", false)
            val theme = prefs.getString("theme", "auto") ?: "auto"
            val primary = prefs.getInt("primary", DEFAULT_PRIMARY)
            val night = when (theme) {
                "dark" -> true
                "light" -> false
                else -> (context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK) ==
                    Configuration.UI_MODE_NIGHT_YES
            }
            val views = RemoteViews(context.packageName, R.layout.innout_widget)
            views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (night) R.drawable.innout_widget_bg_dark
                else R.drawable.innout_widget_bg_light,
            )
            bindTile(
                views,
                R.id.vpn_tile,
                R.id.vpn_icon,
                R.id.vpn_label,
                R.id.vpn_state,
                vpn,
                primary,
                night,
            )
            bindTile(
                views,
                R.id.tailscale_tile,
                R.id.tailscale_icon,
                R.id.tailscale_label,
                R.id.tailscale_state,
                tailscale,
                primary,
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
            tileId: Int,
            iconId: Int,
            labelId: Int,
            stateId: Int,
            on: Boolean,
            primary: Int,
            night: Boolean,
        ) {
            val tileBg = when {
                on && night -> R.drawable.innout_widget_tile_on_dark
                on -> R.drawable.innout_widget_tile_on_light
                night -> R.drawable.innout_widget_tile_off_dark
                else -> R.drawable.innout_widget_tile_off_light
            }
            views.setInt(tileId, "setBackgroundResource", tileBg)
            val ink = if (on) primary else if (night) 0xFFB0B0B0.toInt()
            else 0xFF6B6B6B.toInt()
            val labelInk = if (night) 0xFFFAFAFA.toInt() else 0xFF1F1E1E.toInt()
            views.setTextColor(labelId, labelInk)
            views.setTextViewText(stateId, if (on) "ON" else "OFF")
            views.setTextColor(stateId, ink)
            views.setInt(iconId, "setColorFilter", ink)
        }
    }
}
