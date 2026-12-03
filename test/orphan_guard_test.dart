import 'package:fl_clash/models/config.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('orphan guard predicate on the exact failing rule', () {
    const rule = 'IP-CIDR,100.64.0.0/10,Tailscale,no-resolve';
    final parsed = Rule.parse(rule, id: 0);
    print('ruleAction=${parsed.ruleAction} content=${parsed.content} '
        'ruleTarget=${parsed.ruleTarget} tailscaleProxyName=$tailscaleProxyName');
    final keep = tailscaleProxyName.toUpperCase() !=
        (parsed.ruleTarget?.toUpperCase() ?? '');
    print('keep=$keep');
    expect(parsed.ruleTarget, isNotNull,
        reason: 'Rule.parse must extract the target');
    expect(keep, isFalse, reason: 'orphan rule must be dropped');
  });
}
