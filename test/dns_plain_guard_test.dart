import 'package:fl_clash/common/task.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// DoH/DoT-only resolvers die wholesale when the mobile network resets those
/// TLS connections ("all DNS requests failed"). The assembly must always leave
/// at least one plain-IP nameserver so mihomo's parallel race keeps a lane
/// that survives — while an explicitly configured bare IP wins untouched.
Future<String> assembleYaml(Map<String, dynamic> rawConfig) async {
  final res = await makeRealProfileTask(
    MakeRealProfileState(
      profilesPath: '/tmp',
      profileId: 1,
      rawConfig: rawConfig,
      realPatchConfig: const PatchClashConfig(),
      appendSystemDns: false,
      proxyGroups: [],
      rules: [],
      addedRules: [],
      defaultUA: 'test',
    ),
  );
  return res.yaml;
}

List<String> yamlLines(String yaml) => yaml
    .split('\n')
    .map((line) => line.trim().replaceAll('"', ''))
    .toList();

void main() {
  test('DoH-only nameservers gain the plain guards', () async {
    final lines = yamlLines(
      await assembleYaml({
        'proxies': <String, dynamic>{},
        'rules': <String>['MATCH,PROXY'],
        'dns': <String, dynamic>{
          'enable': true,
          'nameserver': <String>[
            'https://doh.pub/dns-query',
            'https://dns.alidns.com/dns-query',
          ],
        },
      }),
    );
    expect(lines.contains('- 223.5.5.5'), isTrue);
    expect(lines.contains('- 119.29.29.29'), isTrue);
  });

  test('profile without a dns section still gets them (baseline is DoH-only)',
      () async {
    final lines = yamlLines(
      await assembleYaml({
        'proxies': <String, dynamic>{},
        'rules': <String>['MATCH,PROXY'],
      }),
    );
    expect(lines.contains('- 223.5.5.5'), isTrue);
    expect(lines.contains('- 119.29.29.29'), isTrue);
  });

  test('an explicit bare-IP nameserver suppresses the guards', () async {
    final lines = yamlLines(
      await assembleYaml({
        'proxies': <String, dynamic>{},
        'rules': <String>['MATCH,PROXY'],
        'dns': <String, dynamic>{
          'enable': true,
          'nameserver': <String>['223.5.5.5', '119.29.29.29:5353'],
        },
      }),
    );
    // The user's own list survives verbatim; no bare guards appended.
    expect(lines.contains('- 223.5.5.5'), isTrue);
    expect(lines.contains('- 119.29.29.29'), isFalse);
    expect(lines.contains('- 119.29.29.29:5353'), isTrue);
  });

  test('system:// and DoT do not count as plain resolvers', () async {
    final lines = yamlLines(
      await assembleYaml({
        'proxies': <String, dynamic>{},
        'rules': <String>['MATCH,PROXY'],
        'dns': <String, dynamic>{
          'enable': true,
          'nameserver': <String>['system://', 'tls://223.5.5.5:853'],
        },
      }),
    );
    expect(lines.contains('- 223.5.5.5'), isTrue);
    expect(lines.contains('- 119.29.29.29'), isTrue);
  });
}
