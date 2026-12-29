import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/widget_bridge.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:material_color_utilities/hct/hct.dart';
import 'package:material_color_utilities/palettes/tonal_palette.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class VpnManager extends ConsumerStatefulWidget {
  final Widget child;

  const VpnManager({super.key, required this.child});

  @override
  ConsumerState<VpnManager> createState() => _VpnContainerState();
}

class _VpnContainerState extends ConsumerState<VpnManager> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      vpnOptionsProvider.select((state) => state.value?.effective),
      (prev, next) {
        final running = ref.read(runningVpnOptionsProvider)?.effective;
        if (prev != null &&
            next != null &&
            prev != next &&
            running != null &&
            running != next) {
          _showRestartTip();
        }
      },
    );
    ref.listenManual(vpnSettingProvider.select((s) => s.enable), (_, next) {
      if (!next && ref.read(tailscaleSettingProvider).viaProxy) {
        // The tunnel is a mihomo dialer-proxy: once the VPN is off, the
        // Tailscale-in-tunnel switch cannot stay on.
        ref
            .read(tailscaleSettingProvider.notifier)
            .update((state) => state.copyWith(viaProxy: false));
      }
      _syncWidget();
    });
    ref.listenManual(
      tailscaleSettingProvider.select((s) => s.enable),
      (_, _) {
        _syncWidget();
      },
    );
    ref.listenManual(
      tailscaleSettingProvider.select((s) => s.viaProxy),
      (_, _) => _syncWidget(),
    );
    ref.listenManual(isStartProvider, (_, _) => _syncWidget());
    ref.listenManual(
      themeSettingProvider.select((s) => (s.themeMode, s.primaryColor)),
      (_, _) => _syncWidget(),
    );
    ref.listenManual(
      themeSettingProvider.select((s) => s.widgetLowerOffset),
      (_, _) => _syncWidget(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncWidget());
  }

  void _syncWidget() {
    final theme = ref.read(themeSettingProvider);
    final themeMode = theme.themeMode;
    final mode = themeMode.name == 'dark'
        ? 'dark'
        : themeMode.name == 'light'
        ? 'light'
        : 'auto';
    final seed = theme.primaryColor ?? defaultPrimaryColor;
    final palette = TonalPalette.fromHct(Hct.fromInt(seed));
    WidgetBridge.update(
      vpn: ref.read(vpnSettingProvider).enable,
      tailscale: ref.read(tailscaleSettingProvider).enable,
      running: ref.read(isStartProvider),
      theme: mode,
      // Light mode takes the brighter tone, dark mode the deeper one.
      primary: Color(palette.get(80)).toARGB32(),
      primaryDark: Color(palette.get(40)).toARGB32(),
      tailscaleViaProxy: ref.read(tailscaleSettingProvider).viaProxy,
      widgetLowerOffset: theme.widgetLowerOffset,
    );
  }

  void _showRestartTip() {
    dialogs.showNotifier(
      currentAppLocalizations.vpnConfigChangeDetected,
      level: MessageLevel.warning,
      actionState: MessageActionState(
        actionText: currentAppLocalizations.restart,
        action: () async {
          await ref.read(setupActionProvider.notifier).restartVpn();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
