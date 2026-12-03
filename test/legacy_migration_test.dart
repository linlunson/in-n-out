import 'package:fl_clash/common/task.dart';
import 'package:flutter_test/flutter_test.dart';

// Guard for the 2026-10-22 phone regression: the 0.8.99 storage keeps the
// auto-injected tailnet rules (target = virtual "Tailscale" outbound) in
// profiles[].overwrite.standardOverwrite.addedRules. Those must NOT be
// migrated as manual rules, otherwise with Tailscale off the core rejects
// the whole profile: "rules[0] ... proxy [Tailscale] not found".
void main() {
  test('legacy Tailscale rules are not migrated as manual rules', () async {
    final configMap = <String, Object?>{
      'profiles': [
        {
          'id': '7',
          'label': 'yangfan',
          'type': 1,
          'autoUpdateDuration': 86400000000,
          'overwrite': {
            'standardOverwrite': {
              'addedRules': [
                {
                  'id': '1',
                  'value': 'IP-CIDR,100.64.0.0/10,Tailscale,no-resolve',
                },
                {
                  'id': '2',
                  'value': 'IP-CIDR,10.1.30.0/24,Tailscale,no-resolve',
                },
                {
                  'id': '3',
                  'value': 'DOMAIN-SUFFIX,example.com,REJECT',
                },
              ],
            },
          },
        },
      ],
    };

    final data = await migrateLegacyConfig(
      configMap: configMap,
      sourcePath: '/tmp/inn_test_src',
      targetPath: '/tmp/inn_test_dst',
    );

    final targets =
        data.rules
            .map((r) => (r.content ?? ""))
            .where((v) => v.toUpperCase().contains('TAILSCALE'))
            .toList();
    expect(targets, isEmpty, reason: 'Tailscale-target rules must be dropped');
    expect(
      data.rules.any((r) => (r.content ?? "").contains('example.com')),
      isTrue,
      reason: 'unrelated manual rules must survive migration',
    );
  });
}
