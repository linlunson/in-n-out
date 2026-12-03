import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Reads the tsnet LocalAPI that the core starts on a loopback listener and
/// announces in `<state-dir>/localapi.json` (written by the core right after
/// the node starts; see the `tailscale.go` core patch). The tsnet fork guards
/// LocalAPI with the `Sec-Tailscale: localapi` header plus basic-auth cred,
/// both handed out by `tsnet.Server.Loopback()`.
class TailscaleLocalApi {
  const TailscaleLocalApi._();

  static const announcementFileName = 'localapi.json';

  /// Raw `/localapi/v0/status` payload, or null while the node is down: the
  /// announcement may be missing (node never woken) or stale (401/403 after a
  /// core restart before the next tsnet start rewrites it).
  static Future<Map<String, dynamic>?> status(String stateDir) async {
    final response = await _request(
      stateDir,
      method: 'GET',
      path: '/localapi/v0/status',
    );
    final decoded = response == null ? null : jsonDecode(response);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// A disco ping to one tailnet address, the same probe `tailscale ping`
  /// runs. Null when the node is down or the peer did not answer in time.
  static Future<TailscalePing?> ping(
    String stateDir,
    String address, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    final response = await _request(
      stateDir,
      method: 'POST',
      path: '/localapi/v0/ping?ip=$address&type=disco&size=0',
      timeout: timeout,
    );
    if (response == null) {
      return null;
    }
    final decoded = jsonDecode(response);
    if (decoded is! Map) {
      return null;
    }
    final error = decoded['Err'];
    if (error is String && error.isNotEmpty) {
      return null;
    }
    final latency = decoded['LatencySeconds'];
    if (latency is! num || latency <= 0) {
      return null;
    }
    final endpoint = decoded['Endpoint'];
    final relay = decoded['DERPRegionCode'];
    return TailscalePing(
      latencyMs: (latency * 1000).round(),
      direct: endpoint is String && endpoint.isNotEmpty,
      relayCode: relay is String && relay.isNotEmpty ? relay : null,
    );
  }

  static Future<String?> _request(
    String stateDir, {
    required String method,
    required String path,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      final announcement = await _readAnnouncement(stateDir);
      if (announcement == null) {
        return null;
      }
      final (addr, cred) = announcement;
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 3);
      try {
        final request = await client.openUrl(
          method,
          Uri.parse('http://$addr$path'),
        );
        request.headers.set('Sec-Tailscale', 'localapi');
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Basic ${base64Encode(utf8.encode('user:$cred'))}',
        );
        final response = await request.close().timeout(timeout);
        if (response.statusCode != HttpStatus.ok) {
          await response.drain<void>();
          return null;
        }
        return await response.transform(utf8.decoder).join().timeout(timeout);
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      return null;
    }
  }

  static Future<(String, String)?> _readAnnouncement(String stateDir) async {
    try {
      final file = File(
        stateDir + Platform.pathSeparator + announcementFileName,
      );
      if (!await file.exists()) {
        return null;
      }
      final announcement = jsonDecode(await file.readAsString());
      if (announcement is! Map) {
        return null;
      }
      final addr = announcement['addr'];
      final cred = announcement['cred'];
      if (addr is! String || cred is! String || addr.isEmpty) {
        return null;
      }
      return (addr, cred);
    } catch (_) {
      return null;
    }
  }
}

/// One answered disco ping: latency plus whether it took a direct path.
class TailscalePing {
  const TailscalePing({
    required this.latencyMs,
    required this.direct,
    this.relayCode,
  });

  final int latencyMs;
  final bool direct;
  final String? relayCode;
}

/// A peer as the dashboard lists it: a name, its first IPv4 tailnet address,
/// and whether its path is direct or relayed through DERP.
class TailscalePeerSnapshot {
  const TailscalePeerSnapshot({
    required this.name,
    required this.address,
    required this.online,
    required this.direct,
    this.relayCode,
  });

  final String name;
  final String address;
  final bool online;
  final bool direct;
  final String? relayCode;
}

/// A parsed snapshot of the tsnet node the core hosts in process.
class TailscaleNodeSnapshot {
  const TailscaleNodeSnapshot({
    required this.deviceName,
    required this.addresses,
    required this.subnetRoutes,
    required this.tailnetName,
    this.peers = const [],
  });

  /// Node name as registered on the tailnet.
  final String deviceName;

  /// Own tailnet addresses (100.x and fd7a:: ones), without the prefix length.
  final List<String> addresses;

  /// Subnet routes accepted from tailnet peers, as CIDRs.
  final List<String> subnetRoutes;

  /// MagicDNS suffix of the current tailnet, when known.
  final String? tailnetName;

  /// Every peer the netmap knows; the card shows the online ones.
  final List<TailscalePeerSnapshot> peers;

  bool get online => addresses.isNotEmpty;
}

TailscaleNodeSnapshot? parseTailscaleNodeSnapshot(Map<String, dynamic>? status) {
  final self = status?['Self'];
  if (self is! Map) {
    return null;
  }
  final addresses = <String>[];
  // tsnet reports the node's own addresses as `TailscaleIPs`; older status
  // payloads used `Addresses`, other builds only expose `AllowedIPs`. Accept
  // all three so the card never claims offline while the node is running.
  final selfAddresses =
      self['TailscaleIPs'] ?? self['Addresses'] ?? self['AllowedIPs'];
  if (selfAddresses is List) {
    for (final item in selfAddresses.whereType<String>()) {
      addresses.add(item.split('/').first);
    }
  }
  final subnetRoutes = <String>{};
  final peers = <TailscalePeerSnapshot>[];
  final peerMap = status?['Peer'];
  if (peerMap is Map) {
    for (final peer in peerMap.values) {
      if (peer is! Map) {
        continue;
      }
      final primary = peer['PrimaryRoutes'];
      if (primary is List) {
        subnetRoutes.addAll(primary.whereType<String>());
      }
      final tailscaleIPs = peer['TailscaleIPs'];
      if (tailscaleIPs is! List) {
        continue;
      }
      final ips = tailscaleIPs.whereType<String>().toList();
      if (ips.isEmpty) {
        continue;
      }
      // The card shows one line per peer; the IPv4 address is the one a
      // reader recognises from `tailscale status`.
      final address = ips.firstWhere(
        (ip) => !ip.contains(':'),
        orElse: () => ips.first,
      );
      final hostName = '${peer['HostName'] ?? ''}'.trim();
      final dnsName = '${peer['DNSName'] ?? ''}'.trim();
      final name = hostName.isNotEmpty
          ? hostName
          : dnsName.isNotEmpty
          ? dnsName.split('.').first
          : address;
      final curAddr = '${peer['CurAddr'] ?? ''}'.trim();
      final relay = '${peer['Relay'] ?? ''}'.trim();
      peers.add(
        TailscalePeerSnapshot(
          name: name,
          address: address,
          online: peer['Online'] == true,
          direct: curAddr.isNotEmpty,
          relayCode: curAddr.isEmpty && relay.isNotEmpty ? relay : null,
        ),
      );
    }
  }
  peers.sort((a, b) {
    if (a.online != b.online) {
      return a.online ? -1 : 1;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  final tailnet = status?['CurrentTailnet'];
  return TailscaleNodeSnapshot(
    deviceName: '${self['HostName'] ?? ''}',
    addresses: addresses,
    subnetRoutes: [...subnetRoutes],
    tailnetName: tailnet is Map ? tailnet['MagicDNSSuffix'] as String? : null,
    peers: peers,
  );
}
