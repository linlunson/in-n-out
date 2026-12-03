import 'package:fl_clash/common/tailscale_localapi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseTailscaleNodeSnapshot', () {
    test('reads addresses from TailscaleIPs (metacubex status payload)', () {
      final snapshot = parseTailscaleNodeSnapshot({
        'Self': {
          'HostName': 'emulator-innout',
          'TailscaleIPs': ['100.91.243.52', 'fd7a:115c:a1e0::fa39:f336'],
        },
        'Peer': {
          'nodekey:aaa': {
            'PrimaryRoutes': ['10.1.30.0/24', '10.1.20.0/24'],
          },
        },
        'CurrentTailnet': {'MagicDNSSuffix': 'tailc68757.ts.net'},
      });
      expect(snapshot, isNotNull);
      expect(snapshot!.online, isTrue);
      expect(snapshot.addresses, contains('100.91.243.52'));
      expect(snapshot.subnetRoutes, contains('10.1.30.0/24'));
      expect(snapshot.deviceName, 'emulator-innout');
      expect(snapshot.tailnetName, 'tailc68757.ts.net');
    });

    test('falls back to AllowedIPs and Addresses', () {
      final viaAllowed = parseTailscaleNodeSnapshot({
        'Self': {
          'HostName': 'n',
          'AllowedIPs': ['100.1.2.3/32'],
        },
      });
      expect(viaAllowed!.addresses, ['100.1.2.3']);
      final viaAddresses = parseTailscaleNodeSnapshot({
        'Self': {
          'Addresses': ['100.4.5.6/32'],
        },
      });
      expect(viaAddresses!.addresses, ['100.4.5.6']);
    });

    test('lists peers with online flag and path kind', () {
      final snapshot = parseTailscaleNodeSnapshot({
        'Self': {
          'HostName': 'me',
          'TailscaleIPs': ['100.64.0.1'],
        },
        'Peer': {
          'nodekey:direct': {
            'HostName': 'lin-gateway',
            'TailscaleIPs': ['100.106.31.78', 'fd7a::1'],
            'Online': true,
            'CurAddr': '143.244.180.135:41641',
            'Relay': 'lax',
          },
          'nodekey:relay': {
            'HostName': 'lin-a7z',
            'TailscaleIPs': ['100.112.170.15'],
            'Online': true,
            'CurAddr': '',
            'Relay': 'hkg',
          },
          'nodekey:offline': {
            'HostName': 'gone',
            'TailscaleIPs': ['100.99.99.99'],
            'Online': false,
          },
        },
      });
      final peers = snapshot!.peers;
      expect(peers, hasLength(3));
      expect(peers.last.name, 'gone');
      expect(peers.where((peer) => peer.online).map((peer) => peer.name).toSet(),
          {'lin-gateway', 'lin-a7z'});
      final gateway = peers.firstWhere((peer) => peer.name == 'lin-gateway');
      expect(gateway.address, '100.106.31.78');
      expect(gateway.direct, isTrue);
      final relayed = peers.firstWhere((peer) => peer.name == 'lin-a7z');
      expect(relayed.direct, isFalse);
      expect(relayed.relayCode, 'hkg');
    });

    test('offline payload without self stays null', () {
      expect(parseTailscaleNodeSnapshot({'BackendState': 'Stopped'}), isNull);
    });
  });
}
