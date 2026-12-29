/// 国内 IP 直连兜底。
///
/// 订阅通常以 `MATCH,<代理>` 收尾，于是访问国内 IP 也可能被送进机场节点。
/// 这组规则插在第一条 MATCH 之前，只接管「其余全走代理」的那部分流量；
/// 订阅里已有的更靠前规则仍然优先，不影响刻意分流的做法。
library;

/// 兜底规则本身：CN IP 直连。
List<String> cnDirectFallbackRules() => const ['GEOIP,CN,DIRECT'];

/// 把兜底规则插到第一条 MATCH 之前；没有 MATCH 就追加到末尾。
/// 已经是兜底内容的行不重复插入。
List<String> applyCnDirectFallback(List<String> rules) {
  final fallback = cnDirectFallbackRules();
  final present = rules.map((rule) => rule.trim()).toSet();
  final missing = fallback.where((rule) => !present.contains(rule)).toList();
  if (missing.isEmpty) {
    return rules;
  }
  final matchIndex = rules.indexWhere(
    (rule) => rule.trim().toUpperCase().startsWith('MATCH'),
  );
  final insertAt = matchIndex == -1 ? rules.length : matchIndex;
  return [
    ...rules.sublist(0, insertAt),
    ...missing,
    ...rules.sublist(insertAt),
  ];
}
