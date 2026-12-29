package com.follow.clash.plugins

import android.content.Context
import com.follow.clash.widget.InNOutWidgetProvider
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class WidgetPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "innout/widget")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "update" -> {
                val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("vpn", call.argument<Boolean>("vpn") ?: false)
                    .putBoolean("tailscale", call.argument<Boolean>("tailscale") ?: false)
                    .putBoolean("running", call.argument<Boolean>("running") ?: false)
                    .putString("theme", call.argument<String>("theme") ?: "auto")
                    .putInt("primary", (call.argument<Number>("primary")?.toInt()) ?: DEFAULT_PRIMARY)
                    .putInt("primaryDark", (call.argument<Number>("primaryDark")?.toInt()) ?: DEFAULT_PRIMARY)
                    .putBoolean(
                        "tailscaleViaProxy",
                        call.argument<Boolean>("tailscaleViaProxy") ?: false,
                    )
                    .putBoolean(
                        "widgetLowerOffset",
                        call.argument<Boolean>("widgetLowerOffset") ?: false,
                    )
                    .apply()
                InNOutWidgetProvider.updateAll(context)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        private const val PREFS = "innout_widget"
        private val DEFAULT_PRIMARY = 0xFFA855F7.toInt()
    }
}
