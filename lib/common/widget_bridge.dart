import 'package:flutter/services.dart';

/// Pushes the switch state to the native 2x1 home-screen widget.
class WidgetBridge {
  WidgetBridge._();

  static const _channel = MethodChannel('innout/widget');

  static Future<void> update({
    required bool vpn,
    required bool tailscale,
    required bool running,
    required String theme,
    required int primary,
    required int primaryDark,
    required bool tailscaleViaProxy,
    required bool widgetLowerOffset,
  }) async {
    try {
      await _channel.invokeMethod<void>('update', {
        'vpn': vpn,
        'tailscale': tailscale,
        'running': running,
        'theme': theme,
        'primary': primary,
        'primaryDark': primaryDark,
        'tailscaleViaProxy': tailscaleViaProxy,
        'widgetLowerOffset': widgetLowerOffset,
      });
    } catch (_) {
      // The widget only exists on Android; a missing channel is not an error.
    }
  }
}
