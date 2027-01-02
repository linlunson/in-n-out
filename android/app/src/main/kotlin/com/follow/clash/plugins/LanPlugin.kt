package com.follow.clash.plugins

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.NetworkInterface

/// Answers what the device is on: the LAN prefixes of its Wi-Fi, Ethernet and
/// hotspot interfaces (a cellular link is point-to-point and skipped), so the
/// Dart side can leave out tailnet subnet routes that overlap them.
class LanPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "localLanPrefixes") {
            result.success(localLanPrefixes())
            return
        }
        result.notImplemented()
    }

    companion object {
        private const val CHANNEL = "innout/net"

        fun localLanPrefixes(): List<String> {
            val prefixes = ArrayList<String>()
            val interfaces = try {
                NetworkInterface.getNetworkInterfaces()
            } catch (e: Exception) {
                null
            } ?: return prefixes
            for (network in java.util.Collections.list(interfaces)) {
                try {
                    if (!network.isUp || network.isLoopback || network.isPointToPoint) {
                        continue
                    }
                    val addresses = network.interfaceAddresses
                    // A LAN interface carries broadcast addresses; a carrier
                    // link or our own TUN device does not.
                    if (addresses.isEmpty() || addresses.none { it.broadcast != null }) {
                        continue
                    }
                    for (entry in addresses) {
                        val address = entry.address ?: continue
                        val prefix = entry.networkPrefixLength.toInt()
                        if (prefix <= 0 || address.isLoopbackAddress || address.isLinkLocalAddress) {
                            continue
                        }
                        prefixes.add("${address.hostAddress}/$prefix")
                    }
                } catch (_: Exception) {
                }
            }
            return prefixes
        }
    }
}
