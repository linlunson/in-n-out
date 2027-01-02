part of '../state.dart';

@riverpod
UpdateParams updateParams(Ref ref) {
  final authentication = ref.watch(
    networkSettingProvider.select((state) => state.authentication),
  );
  final checkCertificate = ref.watch(
    appSettingProvider.select((state) => state.checkCertificate),
  );
  return ref.watch(
    patchClashConfigProvider.select(
      (state) => state.toUpdateParams(
        authentication: authentication.credentials,
        skipCertVerify: !checkCertificate,
      ),
    ),
  );
}

@riverpod
({PatchClashConfig patchConfig, bool appendSystemDns, bool bypassPrivateRoute})
setupPatch(Ref ref) {
  return (
    patchConfig: ref.watch(
      patchClashConfigProvider.select((state) => state.setupOnly),
    ),
    appendSystemDns: ref.watch(
      networkSettingProvider.select((state) => state.appendSystemDns),
    ),
    // Android's VPN service takes it on its next start instead.
    bypassPrivateRoute:
        system.isDesktop &&
        ref.watch(
          networkSettingProvider.select((state) => state.bypassPrivateRoute),
        ),
  );
}

@riverpod
TrayState trayState(Ref ref) {
  final isStart = ref.watch(runTimeProvider.select((state) => state != null));
  final systemProxy = ref.watch(
    networkSettingProvider.select((state) => state.systemProxy),
  );
  final clashConfig = ref.watch(
    patchClashConfigProvider.select(
      (state) => (
        mode: state.mode,
        mixedPort: state.mixedPort,
        tunEnable: state.tun.enable,
      ),
    ),
  );
  final appSetting = ref.watch(
    appSettingProvider.select(
      (state) =>
          (autoLaunch: state.autoLaunch, showTrayTitle: state.showTrayTitle),
    ),
  );
  final groups = ref.watch(currentGroupsStateProvider).value;
  final selectedMap = ref.watch(selectedMapProvider);
  final safeMode = ref.watch(safeModeProvider);
  final suspended = ref.watch(suspendProvider);
  final hotKeys = _trayHotKeys(ref);

  return TrayState(
    mode: clashConfig.mode,
    port: clashConfig.mixedPort,
    autoLaunch: appSetting.autoLaunch,
    systemProxy: systemProxy,
    tunEnable: clashConfig.tunEnable,
    isStart: isStart,
    suspended: isStart && suspended,
    groups: groups,
    selectedMap: selectedMap,
    showTrayTitle: appSetting.showTrayTitle,
    safeMode: safeMode,
    hotKeys: hotKeys,
  );
}

Map<HotAction, HotKeyAction> _trayHotKeys(Ref ref) {
  final failures = ref.watch(hotKeyFailuresProvider);
  return {
    for (final hotKeyAction in ref.watch(hotKeyActionsProvider))
      if (isValidHotKey(hotKeyAction.modifiers, hotKeyAction.key) &&
          !failures.containsKey(hotKeyAction.action))
        hotKeyAction.action: hotKeyAction,
  };
}

/// Measured delays of the proxies the tray lists, by group and then proxy
/// name. Resolved like a proxy card, so a nested group shows its selection.
@riverpod
Map<String, Map<String, int>> trayDelays(Ref ref) {
  final delayMap = ref.watch(delayDataSourceProvider);
  if (delayMap.isEmpty) {
    return const {};
  }
  final groups = ref.watch(currentGroupsStateProvider).value;
  final allGroups = ref.watch(groupsProvider);
  final selectedMap = ref.watch(selectedMapProvider);
  final defaultTestUrl = ref.watch(
    appSettingProvider.select((state) => state.testUrl),
  );
  final delays = <String, Map<String, int>>{};
  for (final group in groups) {
    final testUrl = group.testUrl.takeFirstValid([defaultTestUrl]);
    final groupDelays = <String, int>{};
    for (final proxy in group.all) {
      final delay = computeProxyDelayState(
        proxyName: proxy.name,
        testUrl: testUrl,
        groups: allGroups,
        selectedMap: selectedMap,
        delayMap: delayMap,
      ).delay;
      if (delay != 0) {
        groupDelays[proxy.name] = delay;
      }
    }
    if (groupDelays.isNotEmpty) {
      delays[group.name] = groupDelays;
    }
  }
  return delays;
}

@riverpod
TrayTitleState trayTitleState(Ref ref) {
  final showTrayTitle = ref.watch(
    appSettingProvider.select((state) => state.showTrayTitle),
  );
  final traffic = ref.watch(
    trafficsProvider.select((state) => state.list.safeLast(const Traffic())),
  );
  return TrayTitleState(showTrayTitle: showTrayTitle, traffic: traffic);
}

@riverpod
HotKeyAction getHotKeyAction(Ref ref, HotAction hotAction) {
  return ref.watch(
    hotKeyActionsProvider.select((state) {
      final index = state.indexWhere((item) => item.action == hotAction);
      return index != -1 ? state[index] : HotKeyAction(action: hotAction);
    }),
  );
}

@riverpod
bool shouldPatchSystemDns(Ref ref) {
  final autoSetSystemDns = ref.watch(
    networkSettingProvider.select((state) => state.autoSetSystemDns),
  );
  if (!autoSetSystemDns || ref.watch(safeModeProvider)) {
    return false;
  }
  final isStart = ref.watch(runTimeProvider.select((state) => state != null));
  final tunEnable = ref.watch(
    patchClashConfigProvider.select((state) => state.tun.enable),
  );
  final authorizationState = ref.watch(authorizedTunEnableProvider);
  return isStart &&
      tunEnable &&
      authorizationState == TunAuthorizationState.authorized;
}

@riverpod
SharedState sharedState(Ref ref) {
  ref.watch(loadedLocaleProvider);
  final currentProfile = ref.watch(
    currentProfileProvider.select(
      (state) => CurrentProfileSelectorState(
        label: state?.label ?? '',
        selectedMap: state?.selectedMap ?? {},
      ),
    ),
  );
  final appSetting = ref.watch(
    appSettingProvider.select(
      (state) => (
        onlyStatisticsProxy: state.onlyStatisticsProxy,
        showStopAction: state.showNotificationStopAction,
        testUrl: state.testUrl,
        checkCertificate: state.checkCertificate,
      ),
    ),
  );
  final currentProfileName = currentProfile.label;
  final tailscaleEnabled = ref.watch(
    tailscaleSettingProvider.select((state) => state.enable),
  );
  final vpnEnabled = ref.watch(
    vpnSettingProvider.select((state) => state.enable),
  );
  final tailscaleName = ref.watch(tailscaleNodeSnapshotProvider).value?.deviceName;
  final proxyName = _selectedProxyLabel(ref) ?? currentProfileName;
  final notificationTitle = switch ((tailscaleEnabled, vpnEnabled)) {
    (true, true) => '${tailscaleName?.isNotEmpty == true ? tailscaleName : 'Tailscale'} · $proxyName',
    (true, false) => tailscaleName?.isNotEmpty == true ? tailscaleName : 'Tailscale',
    (false, true) => proxyName,
    _ => currentProfileName,
  };
  final selectedMap = currentProfile.selectedMap;
  final onlyStatisticsProxy = appSetting.onlyStatisticsProxy;
  final testUrl = appSetting.testUrl;
  return SharedState(
    currentProfileName: currentProfileName,
    notificationTitle: notificationTitle,
    onlyStatisticsProxy: onlyStatisticsProxy,
    showStopAction: appSetting.showStopAction,
    stopText: currentAppLocalizations.stop,
    stopTip: currentAppLocalizations.stopVpn,
    startTip: currentAppLocalizations.startVpn,
    localNetworkTip: currentAppLocalizations.localNetworkDeniedTip,
    setupParams: SetupParams(
      selectedMap: selectedMap,
      testUrl: testUrl,
      skipCertVerify: !appSetting.checkCertificate,
    ),
    vpnOptions: ref.watch(vpnOptionsProvider).value,
  );
}

/// Last subnet routes the live netmap reported. The TUN route list is fixed
/// when VpnService starts, and tsnet learns routes later, so a restart must
/// still be able to see them; cleared only by a tailscale-off.
List<String> _cachedTailscaleRoutes = const [];

/// Seeds the subnet cache from the last session before the first profile build,
/// so reopening a live tunnel does not look like a configuration change.
void setCachedTailscaleRoutes(List<String> routes) {
  _cachedTailscaleRoutes = routes;
}

/// The tailscale settings merged with the subnets the live tailnet announces
/// through accepted subnet routes, so those LANs reach the outbound without
/// the user retyping them (see `TailscaleNodeSnapshot`).
TailscaleProps tailscaleEffectiveProps(Ref ref) {
  final props = ref.watch(tailscaleSettingProvider);
  if (!props.enable) {
    _cachedTailscaleRoutes = const [];
    return props;
  }
  final snapshot = ref.watch(tailscaleNodeSnapshotProvider).value;
  if (snapshot != null && snapshot.subnetRoutes.isNotEmpty) {
    _cachedTailscaleRoutes = snapshot.subnetRoutes;
  }
  final routes = snapshot?.subnetRoutes ?? _cachedTailscaleRoutes;
  if (routes.isEmpty) {
    return props;
  }
  // A tailnet subnet that overlaps this device's own LAN (a phone on
  // 192.168.1.0/24, a tailnet announcing the same) must not be accepted: it
  // would take the local network over.
  final accepted = LocalLan.withoutLocalOverlap(routes);
  if (accepted.isEmpty) {
    return props;
  }
  return props.copyWith(autoRoutes: accepted);
}

/// Non-reactive twin of [tailscaleEffectiveProps] for action method bodies,
/// where `watch` is not tied to a provider lifecycle.
TailscaleProps tailscaleEffectivePropsNow(Ref ref) {
  final props = ref.read(tailscaleSettingProvider);
  if (!props.enable) {
    return props;
  }
  final snapshot = ref.read(tailscaleNodeSnapshotProvider).value;
  if (snapshot != null && snapshot.subnetRoutes.isNotEmpty) {
    _cachedTailscaleRoutes = snapshot.subnetRoutes;
  }
  final routes = snapshot?.subnetRoutes ?? _cachedTailscaleRoutes;
  if (routes.isEmpty) {
    return props;
  }
  // A tailnet subnet that overlaps this device's own LAN (a phone on
  // 192.168.1.0/24, a tailnet announcing the same) must not be accepted: it
  // would take the local network over.
  final accepted = LocalLan.withoutLocalOverlap(routes);
  if (accepted.isEmpty) {
    return props;
  }
  return props.copyWith(autoRoutes: accepted);
}

/// Polls the in-process tsnet node over its LocalAPI announcement. The node
/// starts lazily on the first tailnet-bound dial, so `null` (offline) is the
/// normal answer until something crosses the injected CIDR rules.
@Riverpod(keepAlive: true)
Stream<TailscaleNodeSnapshot?> tailscaleNodeSnapshot(Ref ref) async* {
  final enable = ref.watch(
    tailscaleSettingProvider.select((state) => state.enable),
  );
  if (!enable) {
    yield null;
    return;
  }
  final stateDir = await appPath.tailscalePath;
  final disposed = Completer<void>();
  ref.onDispose(disposed.complete);
  while (!disposed.isCompleted) {
    await LocalLan.refresh();
    yield parseTailscaleNodeSnapshot(await TailscaleLocalApi.status(stateDir));
    await Future.any([
      Future.delayed(const Duration(seconds: 30)),
      disposed.future,
    ]);
  }
}

@Riverpod(keepAlive: true)
Future<List<String>> vpnRouteAddress(Ref ref) async {
  await LocalLan.refresh();
  final routes = ref.watch(
    patchClashConfigProvider.select(
      (state) => Tun(
        routeAddress: state.tun.routeAddress,
        routeExcludeAddress: state.tun.routeExcludeAddress,
      ),
    ),
  );
  final bypassPrivateRoute = ref.watch(
    networkSettingProvider.select((state) => state.bypassPrivateRoute),
  );
  final tailscale = tailscaleEffectiveProps(ref);
  return routes
      .copyWith(routeAddress: tailscale.mergeRoutes(routes.routeAddress))
      .vpnRouteAddress(
        bypassPrivateRoute: bypassPrivateRoute,
        // Tailnet subnets (10.1.x/24 …) live inside the bypassed private
        // ranges; keep them in the VpnService route list or their packets
        // never reach the TUN and every tailnet access times out.
        keepRoutes: tailscale.enable
            ? tailscale.effectiveRoutes
            : const <String>[],
      );
}

@Riverpod(keepAlive: true)
Future<VpnOptions> vpnOptions(Ref ref) async {
  final networkSetting = ref.watch(
    networkSettingProvider.select(
      (state) => (
        bypassDomain: state.bypassDomain,
        authenticated: state.authentication.credentials.isNotEmpty,
      ),
    ),
  );
  final clashConfig = ref.watch(
    patchClashConfigProvider.select(
      (state) => (tun: state.tun, mixedPort: state.mixedPort),
    ),
  );
  final vpnSetting = ref.watch(vpnSettingProvider);
  final tailscale = ref.watch(tailscaleSettingProvider);
  final safeMode = ref.watch(safeModeProvider);
  final routeAddress = ref.watch(vpnRouteAddressProvider.future);
  final tun = clashConfig.tun;
  return VpnOptions(
    // Tailscale needs the TUN even with the proxy switch off: it is the only
    // channel that hands 10.1.x subnets to tsnet.
    enable: (vpnSetting.enable || tailscale.enable) && !safeMode,
    stack: tun.stack.name,
    // VpnService.setHttpProxy cannot carry credentials, so an authenticated
    // mixed port is left to TUN instead of declared as the system proxy.
    systemProxy:
        vpnSetting.enable &&
        vpnSetting.systemProxy &&
        !networkSetting.authenticated &&
        !safeMode,
    port: clashConfig.mixedPort,
    ipv6: vpnSetting.ipv6,
    dnsHijacking: vpnSetting.dnsHijacking,
    accessControlProps: vpnSetting.accessControlProps,
    allowBypass: vpnSetting.allowBypass,
    bypassDomain: networkSetting.bypassDomain,
    routeAddress: await routeAddress,
    mtu: tun.mtu,
    congestionController: tun.congestionController,
  );
}

@riverpod
class AccessControlState extends _$AccessControlState
    with AutoDisposeNotifierMixin {
  @override
  AccessControlProps build() => const AccessControlProps();
}

@riverpod
bool suspend(Ref ref) {
  final currentSSID = ref.watch(currentSSIDProvider);
  final excludeSSIDs = ref.watch(excludeSSIDsProvider);
  return excludeSSIDs.contains(currentSSID);
}

const _builtinOutboundNames = {'DIRECT', 'REJECT', 'REJECT-DROP', 'PASS'};

String? _selectedProxyLabel(Ref ref) {
  final selectedMap = ref.watch(selectedMapProvider);
  for (final group in selectedMap.keys) {
    final name = ref.watch(selectedProxyNameProvider(group));
    if (name != null &&
        name.isNotEmpty &&
        !_builtinOutboundNames.contains(name)) {
      return name;
    }
  }
  return null;
}
