import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/service_probe.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/providers/route_state.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/icons/tailscale_glyph.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/probe_start_hold.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'intranet_ip.dart' show copyToClipboard;

const _builtinOutbounds = {'DIRECT', 'REJECT', 'REJECT-DROP', 'PASS'};

bool isBuiltinOutbound(String name) => _builtinOutbounds.contains(name);

/// The status card: the current tailnet node and the current proxy node, each
/// with a one-tap address, and the two power switches at the foot.
class CurrentOutboundCard extends ConsumerStatefulWidget {
  const CurrentOutboundCard({super.key});

  @override
  ConsumerState<CurrentOutboundCard> createState() =>
      _CurrentOutboundCardState();
}

class _CurrentOutboundCardState extends ConsumerState<CurrentOutboundCard>
    with ProbeStartHold<CurrentOutboundCard> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier)..watch(routedOutbound);
  }

  @override
  void dispose() {
    _probe.unwatch(routedOutbound);
    super.dispose();
  }

  void _refresh(String? ip) {
    _probe.refresh(const [routedOutbound]);
    if (ip != null) {
      ref.invalidate(ipQualityProvider(ip));
    }
  }

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final appLocalizations = context.appLocalizations;
    final entry = ref.watch(
      outboundIpProbeProvider.select((state) => state.entryOf(routedOutbound)),
    );
    final ipInfo = entry.value;
    final phase = shownPhase(entry);
    final failed = phase == ProbePhase.failed && ipInfo == null;
    final loading = ipInfo == null && !failed;
    final snapshot = ref.watch(tailscaleNodeSnapshotProvider).value;
    return DashboardCard(
      padding: dashboardCardPadding(density),
      semanticLabel: appLocalizations.tunnelStatus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.status,
            title: appLocalizations.tunnelStatus,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: _NodeBlock(
                  children: [
                    _NodeGroup(
                      name: snapshot?.deviceName,
                      ip: snapshot?.addresses.firstOrNull,
                      loading: false,
                    ),
                    const SizedBox(height: 10),
                    _SwitchTile(
                      title: appLocalizations.tailscale,
                      tailscale: true,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _NodeBlock(
                  children: [
                    _NodeGroup(
                      name: _proxyName(ref),
                      ip: ipInfo?.ip,
                      loading: loading,
                      failed: failed,
                      onRetry: () => _refresh(ipInfo?.ip),
                    ),
                    const SizedBox(height: 10),
                    _SwitchTile(
                      title: '混淆',
                      tailscale: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String? _proxyName(WidgetRef ref) {
    final route = ref.watch(routeTrackerProvider);
    if (!route.proxied) {
      return 'DIRECT';
    }
    final selectedMap = ref.watch(selectedMapProvider);
    for (final group in selectedMap.keys) {
      final name = ref.watch(selectedProxyNameProvider(group));
      if (name != null && name.isNotEmpty && !isBuiltinOutbound(name)) {
        return name;
      }
    }
    return null;
  }
}

/// The light-gray inset block the two node columns sit on, matching the
/// network-speed sub-cards.
class _NodeBlock extends StatelessWidget {
  const _NodeBlock({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DashboardBlock(
      radius: DashboardCorner.mobileBlock,
      color: DashboardColors.of(context).tone,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

/// One line for the node name, one for its address; the address copies itself.
class _NodeGroup extends StatelessWidget {
  const _NodeGroup({
    required this.name,
    required this.ip,
    required this.loading,
    this.failed = false,
    this.onRetry,
  });

  final String? name;
  final String? ip;
  final bool loading;
  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final appLocalizations = context.appLocalizations;
    final nameStyle = AppTextStyle.subheadline
        .of(context, emphasized: true)
        .copyWith(color: colorScheme.onSurface);
    final ipStyle = AppTextStyle.caption1
        .of(context, emphasized: true)
        .toTabular
        .copyWith(color: colorScheme.onSurfaceVariant);
    final address = ip;
    final nameHeight = (nameStyle.fontSize ?? 14) * 1.25 * 2;
    final ipHeight = (ipStyle.fontSize ?? 12) * 1.3 + 8;
    final Widget ipLine = loading
        ? SkeletonText(width: 90, style: ipStyle)
        : address != null
        ? Semantics(
            label: appLocalizations.copy,
            button: true,
            child: InkWell(
              onTap: () => copyToClipboard(context, address),
              customBorder: AppShape.xs,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: DashboardFitText(address, style: ipStyle),
              ),
            ),
          )
        : Text(
            failed ? appLocalizations.serviceFailed : '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ipStyle.copyWith(color: failed ? colorScheme.error : null),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: nameHeight,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              name?.isNotEmpty == true ? name! : '—',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: nameStyle,
            ),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: ipHeight,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ipLine,
          ),
        ),
      ],
    );
  }
}

/// One power switch at the foot of its node block: a tap flips the feature.
class _SwitchTile extends ConsumerWidget {
  const _SwitchTile({
    required this.title,
    required this.tailscale,
  });

  final String title;
  final bool tailscale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = tailscale
        ? ref.watch(tailscaleSettingProvider.select((state) => state.enable))
        : ref.watch(vpnSettingProvider.select((state) => state.enable));
    return _PowerTile(
      icon: tailscale
          ? TailscaleGlyph(
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          : GlyphIcon(
              AppGlyphs.vpn,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      title: title,
      value: value,
      onTap: () {
        if (tailscale) {
          ref
              .read(tailscaleSettingProvider.notifier)
              .update((state) => state.copyWith(enable: !value));
        } else {
          ref
              .read(vpnSettingProvider.notifier)
              .update((state) => state.copyWith(enable: !value));
        }
        _syncPower(ref);
      },
    );
  }
}

void _syncPower(WidgetRef ref) {
  final run = ref.read(vpnSettingProvider).enable ||
      ref.read(tailscaleSettingProvider).enable;
  ref.invalidate(vpnOptionsProvider);
  final initialize = run && !ref.read(initProvider);
  unawaited(
    globalState.safeRun(
      () => ref
          .read(setupActionProvider.notifier)
          .setRunning(run, initialize: initialize),
    ),
  );
  ref.read(setupActionProvider.notifier).applyProfileDebounce(force: true);
}

class _PowerTile extends StatelessWidget {
  const _PowerTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ink = value
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    return DashboardBlock(
      radius: DashboardCorner.tab,
      color: value ? colorScheme.primaryContainer : null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          icon,
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}
