import 'package:fl_clash/common/cn_direct_rules.dart';
import 'package:fl_clash/common/task.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// 订阅末尾的 `MATCH,<代理>` 会把国内 IP 也送进机场节点。兜底只有一条
/// GEOIP,CN,DIRECT，必须插在 MATCH 之前、不重复插入、没有 MATCH 时追加。
void main() {
  test('fallback is a single GEOIP,CN,DIRECT inserted before MATCH', () {
    final out = applyCnDirectFallback([
      'DOMAIN-SUFFIX,example.com,PROXY',
      'MATCH,PROXY',
    ]);
    expect(cnDirectFallbackRules(), ['GEOIP,CN,DIRECT']);
    final geoAt = out.indexOf('GEOIP,CN,DIRECT');
    final matchAt = out.indexWhere((r) => r.startsWith('MATCH'));
    expect(geoAt, greaterThanOrEqualTo(0));
    expect(matchAt, greaterThan(geoAt));
  });

  test('appends when the profile has no MATCH', () {
    final out = applyCnDirectFallback(['DOMAIN-SUFFIX,example.com,PROXY']);
    expect(out.last, 'GEOIP,CN,DIRECT');
    expect(out.length, 2);
  });

  test('is idempotent', () {
    final once = applyCnDirectFallback(['MATCH,PROXY']);
    final twice = applyCnDirectFallback(once);
    expect(twice, once);
  });

  test('keeps an existing MATCH target untouched', () {
    final out = applyCnDirectFallback(['MATCH,节点-A']);
    expect(out.last, 'MATCH,节点-A');
  });

  test('profile assembly inserts the fallback before MATCH when enabled',
      () async {
    final res = await makeRealProfileTask(
      const MakeRealProfileState(
        profilesPath: '/tmp',
        profileId: 1,
        rawConfig: {
          'proxies': <String, dynamic>{},
          'rules': <String>['MATCH,PROXY'],
        },
        realPatchConfig: PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: [],
        rules: [],
        addedRules: [],
        defaultUA: 'test',
        cnDirectFallback: true,
      ),
    );
    final yaml = res.yaml;
    final matchAt = yaml.indexOf('MATCH,PROXY');
    final geoAt = yaml.indexOf('GEOIP,CN,DIRECT');
    expect(geoAt, greaterThan(0));
    expect(matchAt, greaterThan(geoAt));
  });

  test('cnDirectFallback=false leaves the profile alone', () async {
    final res = await makeRealProfileTask(
      const MakeRealProfileState(
        profilesPath: '/tmp',
        profileId: 1,
        rawConfig: {
          'proxies': <String, dynamic>{},
          'rules': <String>['MATCH,PROXY'],
        },
        realPatchConfig: PatchClashConfig(),
        appendSystemDns: false,
        proxyGroups: [],
        rules: [],
        addedRules: [],
        defaultUA: 'test',
      ),
    );
    expect(res.yaml.contains('GEOIP,CN,DIRECT'), isFalse);
  });
}
