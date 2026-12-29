import 'package:fl_clash/ui/icons/icons.dart';
import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/tailscale_glyph.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';

/// The tsnet node the core hosts in process: its own tailnet address, then a
/// line per online peer with a disco-ping latency. Direct paths are tinted
/// green and DERP-relayed paths orange, so a slow relay stands out at a
/// glance. Offline peers are not listed; the ping loop stops with the card.
class TailscaleStatusCard extends ConsumerStatefulWidget {
  const TailscaleStatusCard({super.key});

  @override
  ConsumerState<TailscaleStatusCard> createState() =>
      _TailscaleStatusCardState();
}

class _TailscaleStatusCardState extends ConsumerState<TailscaleStatusCard> {
  static const _pingInterval = Duration(seconds: 15);
  static const _pingTimeout = Duration(milliseconds: 3000);

  Timer? _timer;
  var _pinging = false;
  final _latency = <String, int>{};
  final _direct = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_pingInterval, (_) => _pingPeers());
    WidgetsBinding.instance.addPostFrameCallback((_) => _pingPeers());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _pingPeers() async {
    if (_pinging) {
      return;
    }
    final snapshot = ref.read(tailscaleNodeSnapshotProvider).value;
    final enable = ref.read(tailscaleSettingProvider).enable;
    if (!enable || snapshot == null || !snapshot.online) {
      if (_latency.isNotEmpty && mounted) {
        setState(() {
          _latency.clear();
          _direct.clear();
        });
      }
      return;
    }
    final peers = snapshot.peers.where((peer) => peer.online).toList();
    final online = peers.map((peer) => peer.address).toSet();
    _pinging = true;
    try {
      final stateDir = await appPath.tailscalePath;
      final latency = <String, int>{};
      final direct = <String, bool>{};
      for (final peer in peers) {
        final ping = await TailscaleLocalApi.ping(
          stateDir,
          peer.address,
          timeout: _pingTimeout,
        );
        if (ping != null) {
          latency[peer.address] = ping.latencyMs;
          direct[peer.address] = ping.direct;
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _latency
          ..removeWhere((address, _) => !online.contains(address))
          ..addAll(latency);
        _direct
          ..removeWhere((address, _) => !online.contains(address))
          ..addAll(direct);
      });
    } finally {
      _pinging = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final mobile = !density.isDesktop;
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final enable = ref.watch(
      tailscaleSettingProvider.select((state) => state.enable),
    );
    final snapshot = ref.watch(tailscaleNodeSnapshotProvider).value;
    final address = enable ? snapshot?.addresses.firstOrNull : null;
    final peers = enable && snapshot != null
        ? snapshot.peers.where((peer) => peer.online).toList()
        : const <TailscalePeerSnapshot>[];
    return DashboardCard(
      semanticLabel: appLocalizations.tailscale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          DashboardCardHeader(
            icon: TailscaleGlyph(
              size: DashboardCardHeader.glyphSize,
              color: colorScheme.onSurfaceVariant,
            ),
            title: appLocalizations.tailscaleStatusCard,
            trailing: [if (enable) const _ViaMihomoSwitch()],
          ),
          if (address == null) ...[
            SizedBox(height: mobile ? 10 : 8),
            Text(
              appLocalizations.tailscaleNotOnline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardText.unit(
                context,
              ).copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],

          if (peers.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final peer in peers) ...[
              const SizedBox(height: 6),
              _TailscalePeerRow(
                peer: peer,
                latencyMs: _latency[peer.address],
                direct: _direct[peer.address],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// The Tailscale-in-mihomo switch, in the card's header: when on, every tsnet
/// packet rides the selected mihomo proxy instead of going out on its own.
class _ViaMihomoSwitch extends ConsumerWidget {
  const _ViaMihomoSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final rawValue = ref.watch(
      tailscaleSettingProvider.select((state) => state.viaProxy),
    );
    final vpnEnabled = ref.watch(
      vpnSettingProvider.select((state) => state.enable),
    );
    // Rides mihomo, so it is only live while the VPN itself is.
    final value = rawValue && vpnEnabled;
    final ink = value
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    final style = AppTextStyle.caption1
        .of(context, emphasized: true)
        .copyWith(color: ink);
    return DashboardBlock(
      radius: DashboardCorner.tab,
      color: value ? colorScheme.primaryContainer : null,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () {
        if (!vpnEnabled) {
          return;
        }
        ref
            .read(tailscaleSettingProvider.notifier)
            .update((state) => state.copyWith(viaProxy: !value));
        ref
            .read(setupActionProvider.notifier)
            .applyProfileDebounce(force: true);
      },
      semanticLabel: appLocalizations.tailscaleViaProxy,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          GlyphIcon(AppGlyphs.shuffle, size: 14, color: ink),
          Text(
            appLocalizations.tailscaleViaProxyShort,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          Text(value ? 'ON' : 'OFF', style: style),
        ],
      ),
    );
  }
}

/// One online peer: the name shrinks to a single complete line where it fits,
/// with the latency on the right. Green means the path is direct, orange that
/// it rides DERP.
class _TailscalePeerRow extends StatelessWidget {
  const _TailscalePeerRow({
    required this.peer,
    required this.latencyMs,
    required this.direct,
  });

  final TailscalePeerSnapshot peer;
  final int? latencyMs;

  /// Null until a disco ping answers: the theme block is the neutral state,
  /// so a stale `CurAddr` never paints a relayed peer as direct.
  final bool? direct;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    // Direct paths keep the theme's block tone; only a DERP relay is tinted.
    final container = direct == false ? colorScheme.warningContainer : null;
    final ink = direct == false ? colorScheme.onWarningContainer : null;
    final nameStyle = AppTextStyle.footnote
        .of(context, emphasized: true)
        .copyWith(color: ink);
    final pingStyle = AppTextStyle.caption1
        .of(context, emphasized: true)
        .toTabular
        .copyWith(color: ink);
    final latency = latencyMs;
    return Semantics(
      label: peer.name,
      value: latency == null ? null : '$latency ms',
      child: DashboardBlock(
        radius: DashboardCorner.tab,
        color: container,
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
        child: Row(
          spacing: 8,
          children: [
            // One line, ellipsized: the row keeps its height whatever the
            // peer is called.
            Expanded(
              child: Text(
                peer.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
            ),
            Text(latency == null ? '—' : '$latency ms', style: pingStyle),
          ],
        ),
      ),
    );
  }
}
