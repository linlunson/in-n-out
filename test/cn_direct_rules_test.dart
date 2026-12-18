import 'package:fl_clash/common/cn_direct_rules.dart';
import 'package:fl_clash/common/task.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// 京东/微信这类纯国内应用被订阅末尾的 `MATCH,<代理>` 送进机场节点后
/// 延迟翻倍、QUIC 回退 TCP，表现为卡顿。兜底规则必须插在 MATCH 之前，
/// 且不能重复插入、不能在没有 MATCH 时丢失。
void main() {
  test('fallback lands before the MATCH rule', () {
    final rules = [
      'DOMAIN-SUFFIX,example.com,PROXY',
      'MATCH,PROXY',
    ];
    final out = applyCnDirectFallback(rules);
    final matchAt = out.indexWhere((r) => r.startsWith('MATCH'));
    final jdAt = out.indexWhere((r) => r == 'DOMAIN-SUFFIX,jd.com,DIRECT');
    final geoAt = out.indexWhere((r) => r == 'GEOIP,CN,DIRECT');
    expect(jdAt, greaterThanOrEqualTo(0));
    expect(geoAt, greaterThan(jdAt));
    expect(matchAt, greaterThan(geoAt));
  });

  test('appends when the profile has no MATCH', () {
    final out = applyCnDirectFallback(['DOMAIN-SUFFIX,example.com,PROXY']);
    expect(out.last, 'GEOIP,CN,DIRECT');
    expect(out.length, 1 + cnDirectFallbackRules().length);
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

  test('profile assembly inserts the fallback before MATCH', () async {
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
    final yaml = res.yaml;
    final matchAt = yaml.indexOf('MATCH,PROXY');
    final jdAt = yaml.indexOf('DOMAIN-SUFFIX,jd.com,DIRECT');
    expect(jdAt, greaterThan(0));
    expect(matchAt, greaterThan(jdAt));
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
        cnDirectFallback: false,
      ),
    );
    expect(res.yaml.contains('DOMAIN-SUFFIX,jd.com,DIRECT'), isFalse);
  });
}
