/// 国内应用直连兜底规则。
///
/// 订阅通常以 `MATCH,<代理>` 收尾，于是京东、微信这类纯国内应用也被
/// 送进机场节点：延迟翻倍、QUIC 握手超时后回退 TCP，表现就是“卡顿”。
/// 这组规则插在第一条 MATCH 之前，只接管“其余全走代理”的那部分流量；
/// 订阅里已有的更靠前规则仍然优先，不影响刻意分流的做法。
library;

/// 按应用整理的国内域名后缀。GEOIP 兜不住走海外 Anycast 的国内服务，
/// 所以域名清单先行，IP 兜底在后。
const kCnDirectDomains = <String>[
  // 京东
  'jd.com',
  '360buyimg.com',
  'jdpay.com',
  // 微信 / QQ / 腾讯系
  'qq.com',
  'weixin.com',
  'wechat.com',
  'qpic.cn',
  'gtimg.com',
  'myqcloud.com',
  'qlogo.cn',
  'tencent.com',
  // 阿里 / 淘宝 / 支付宝
  'taobao.com',
  'tmall.com',
  'alipay.com',
  'alicdn.com',
  // 字节 / 抖音
  'bytedance.com',
  'byteimg.com',
  'douyin.com',
  'snssdk.com',
  // 百度
  'baidu.com',
  'bdstatic.com',
  'bdimg.com',
  // 网易
  '163.com',
  'netease.com',
];

/// 兜底规则本身：域名直连在前，CN IP 兜底在后。
List<String> cnDirectFallbackRules() => [
  ...kCnDirectDomains.map((domain) => 'DOMAIN-SUFFIX,$domain,DIRECT'),
  'GEOIP,CN,DIRECT',
];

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
