import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The device's own LAN prefixes (Wi-Fi, Ethernet, hotspot), reported by the
/// Android side. A tailnet subnet route that overlaps one of these must not be
/// accepted: it would hand the local network over to the tailnet.
class LocalLan {
  LocalLan._();

  static const _channel = MethodChannel('innout/net');

  static List<String> _prefixes = const [];

  static List<String> get prefixes => _prefixes;

  /// Re-reads the device's interfaces; cheap enough to call before a route
  /// list is rebuilt.
  static Future<void> refresh() async {
    try {
      final result = await _channel.invokeMethod<List<Object?>>(
        'localLanPrefixes',
      );
      _prefixes =
          result?.whereType<String>().toList(growable: false) ?? const [];
    } catch (_) {
      // Not on Android (or no channel): nothing to compare against.
    }
  }

  /// Drops the routes that overlap the device's own LAN — a tailnet announcing
  /// 192.168.1.0/24 while the phone sits on that LAN must not take it over.
  static List<String> withoutLocalOverlap(
    Iterable<String> routes, {
    List<String>? local,
  }) {
    final own = local ?? _prefixes;
    if (own.isEmpty) {
      return routes.toList(growable: false);
    }
    final kept = <String>[];
    for (final route in routes) {
      final hit = own.where((prefix) => cidrOverlaps(route, prefix));
      if (hit.isNotEmpty) {
        debugPrint(
          '[Tailscale] route $route left out: overlaps local ${hit.first}',
        );
        continue;
      }
      kept.add(route);
    }
    return kept;
  }
}

class _Cidr {
  const _Cidr(this.v6, this.network, this.bits);

  final bool v6;
  final BigInt network;
  final int bits;
}

_Cidr? _parseCidr(String raw) {
  final text = raw.trim();
  final slash = text.indexOf('/');
  if (slash <= 0) {
    return null;
  }
  final address = InternetAddress.tryParse(text.substring(0, slash));
  final bits = int.tryParse(text.substring(slash + 1));
  if (address == null || bits == null) {
    return null;
  }
  final bytes = address.rawAddress;
  final total = bytes.length * 8;
  if (bits < 0 || bits > total) {
    return null;
  }
  var value = BigInt.zero;
  for (final byte in bytes) {
    value = (value << 8) | BigInt.from(byte);
  }
  final shift = total - bits;
  final network = shift == 0 ? value : (value >> shift) << shift;
  return _Cidr(address.type == InternetAddressType.IPv6, network, bits);
}

/// Whether two CIDRs share any address.
bool cidrOverlaps(String a, String b) {
  final left = _parseCidr(a);
  final right = _parseCidr(b);
  if (left == null || right == null || left.v6 != right.v6) {
    return false;
  }
  final total = left.v6 ? 128 : 32;
  final shared = left.bits < right.bits ? left.bits : right.bits;
  final shift = total - shared;
  return (left.network >> shift) == (right.network >> shift);
}
