import 'package:fl_clash/common/local_lan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a subnet is left out when it overlaps the local LAN', () {
    const local = ['192.168.1.5/24'];
    final kept = LocalLan.withoutLocalOverlap(const [
      '192.168.1.0/24',
      '100.100.1.0/24',
      '10.1.30.0/24',
      '192.168.1.128/25',
      '192.168.2.0/24',
    ], local: local);
    expect(kept, ['100.100.1.0/24', '10.1.30.0/24', '192.168.2.0/24']);
  });

  test('overlap covers supernets, subnets and is family aware', () {
    expect(cidrOverlaps('192.168.1.0/24', '192.168.1.128/25'), isTrue);
    expect(cidrOverlaps('10.0.0.0/8', '10.1.30.0/24'), isTrue);
    expect(cidrOverlaps('192.168.1.0/24', '192.168.2.0/24'), isFalse);
    expect(cidrOverlaps('100.64.0.0/10', '10.1.0.0/16'), isFalse);
    expect(cidrOverlaps('fd00::/8', 'fd12:3456::/32'), isTrue);
    expect(cidrOverlaps('fd00::/8', 'fe80::/10'), isFalse);
    expect(cidrOverlaps('192.168.1.0/24', 'fd00::/8'), isFalse);
  });

  test('unparsable entries stay untouched', () {
    final kept = LocalLan.withoutLocalOverlap(const ['', 'nonsense'], local: const ['192.168.1.0/24']);
    expect(kept, ['', 'nonsense']);
  });

  test('no local prefixes means nothing is dropped', () {
    expect(
      LocalLan.withoutLocalOverlap(const ['192.168.1.0/24'], local: const []),
      ['192.168.1.0/24'],
    );
  });
}
