import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/tailscale_glyph.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The tailscale outbound lives in the generated core config, so any edit
/// here must re-run the profile setup, not just push update params.
ConfigWriter<T> _tailscaleWriter<T>(
  TailscaleProps Function(TailscaleProps state, T value) update,
) {
  return (ref, value) {
    ref
        .read(tailscaleSettingProvider.notifier)
        .update((state) => update(state, value));
    ref.read(setupActionProvider.notifier).applyProfileDebounce(silence: true);
  };
}

ConfigToggleItem _tailscaleToggle({
  required ConfigLabel title,
  required bool Function(TailscaleProps state) select,
  required TailscaleProps Function(TailscaleProps state, bool value) write,
  ConfigLabel? subtitle,
}) {
  return ConfigToggleItem(
    title: title,
    selector: tailscaleSettingProvider.select(select),
    onChanged: _tailscaleWriter(write),
  );
}

final _hostnameRegExp = RegExp(r'^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$');

/// A text row that tolerates an empty value, unlike [ConfigTextItem] whose
/// dialog rejects blanks; every tailscale string field is optional.
class _OptionalTextItem extends ConsumerWidget {
  const _OptionalTextItem({
    required this.title,
    required this.select,
    required this.write,
    required this.placeholder,
    this.desc,
    this.validator,
    this.maxLength = TextInputLimits.url,
    this.keyboardType,
  });

  final ConfigLabel title;
  final String Function(TailscaleProps state) select;
  final TailscaleProps Function(TailscaleProps state, String value) write;
  final ConfigLabel placeholder;
  final ConfigLabel? desc;
  final String? Function(String value, AppLocalizations l10n)? validator;
  final int maxLength;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final value = ref.watch(tailscaleSettingProvider.select(select));
    final label = title(appLocalizations);
    return ListItem.input(
      title: Text(label),
      subtitle: Text(
        value.isNotEmpty ? value : (desc?.call(appLocalizations) ?? ''),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      dialogTitle: label,
      value: value,
      maxLength: maxLength,
      keyboardType: keyboardType,
      validator: (input) {
        final text = (input ?? '').trim();
        if (text.isEmpty) {
          return null;
        }
        return validator?.call(text, appLocalizations);
      },
      onChanged: (input) {
        final text = (input ?? '').trim();
        _tailscaleWriter(write)(ref, text);
      },
    );
  }
}

class TailscaleSettingView extends StatelessWidget {
  const TailscaleSettingView({super.key});

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
      ).copyWith(top: context.contentTopPadding, bottom: 16),
      children: [
        generateSection(items: [const TailscaleEnableItem()]),
        generateSection(
          title: appLocalizations.tailscale,
          items: const [
            TailscaleAuthKeyItem(),
            TailscaleControlUrlItem(),
            TailscaleHostnameItem(),
            TailscaleEphemeralItem(),
          ],
        ),
        generateSection(
          title: appLocalizations.options,
          items: const [
            TailscaleAcceptRoutesItem(),
            TailscaleTransportItem(),
            TailscaleViaProxyItem(),
            TailscaleDialerProxyItem(),
            TailscaleUdpItem(),
            TailscaleExitNodeItem(),
            TailscaleExitNodeAllowLanItem(),
          ],
        ),
        generateSection(
          title: 'DNS',
          items: const [TailscaleDnsItem()],
          footer: appLocalizations.tailscaleDnsDesc,
        ),
        generateSection(
          title: appLocalizations.tailscaleRouteAddressTs,
          items: const [TailscaleRouteAddressItem()],
          footer: appLocalizations.tailscaleRouteAddressDesc,
        ),
        const _TailscaleAutoRoutesItem(),
        const _TailscaleStatusItem(),
      ],
    );
  }
}

/// Subnets announced by the live tailnet (accepted subnet routes). They join
/// the generated ruleset automatically and deliberately stay out of the
/// manual list above, which the user owns.
class _TailscaleAutoRoutesItem extends ConsumerWidget {
  const _TailscaleAutoRoutesItem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enable = ref.watch(
      tailscaleSettingProvider.select((state) => state.enable),
    );
    if (!enable) {
      return const SizedBox.shrink();
    }
    final snapshot = ref.watch(tailscaleNodeSnapshotProvider).value;
    final routes = snapshot?.subnetRoutes ?? const <String>[];
    if (routes.isEmpty) {
      return const SizedBox.shrink();
    }
    return generateSection(
      title: context.appLocalizations.tailscaleAutoRoutes,
      items: [ListItem(title: Text(routes.join('\n')))],
    );
  }
}

/// Live node card: tailnet address and device name once tsnet has woken up,
/// an offline hint while it waits for the first tailnet-bound connection.
class _TailscaleStatusItem extends ConsumerWidget {
  const _TailscaleStatusItem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enable = ref.watch(
      tailscaleSettingProvider.select((state) => state.enable),
    );
    if (!enable) {
      return const SizedBox.shrink();
    }
    final appLocalizations = context.appLocalizations;
    final snapshot = ref.watch(tailscaleNodeSnapshotProvider).value;
    final address = snapshot?.addresses.firstOrNull;
    return generateSection(
      items: [
        ListItem(
          leading: const TailscaleGlyphIcon(size: 18),
          title: Text(address ?? appLocalizations.tailscaleNotOnline),
          subtitle: snapshot == null || snapshot.deviceName.isEmpty
              ? null
              : Text(
                  [
                    snapshot.deviceName,
                    if (snapshot.tailnetName != null) snapshot.tailnetName!,
                  ].join(' · '),
                ),
        ),
      ],
    );
  }
}

class TailscaleEnableItem extends ConsumerWidget {
  const TailscaleEnableItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(patchClashConfigProvider.select((s) => s.mode));
    return _tailscaleToggle(
      title: (l) => l.tailscale,
      subtitle: mode == Mode.global
          ? (l) => '${l.tailscaleDesc}. ${l.tailscaleGlobalModeTip}'
          : (l) => l.tailscaleDesc,
      select: (state) => state.enable,
      write: (state, value) => state.copyWith(enable: value),
    );
  }
}

class TailscaleAuthKeyItem extends ConsumerWidget {
  const TailscaleAuthKeyItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OptionalTextItem(
      title: (l) => l.tailscaleAuthKey,
      desc: (l) => l.tailscaleAuthKeyDesc,
      placeholder: (l) => l.defaultText,
      select: (state) => state.authKey,
      write: (state, value) => state.copyWith(authKey: value),
      maxLength: TextInputLimits.password,
    );
  }
}

class TailscaleControlUrlItem extends ConsumerWidget {
  const TailscaleControlUrlItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OptionalTextItem(
      title: (l) => l.tailscaleControlUrl,
      desc: (l) => l.tailscaleControlUrlDesc,
      placeholder: (l) => l.defaultText,
      select: (state) => state.controlUrl,
      write: (state, value) => state.copyWith(controlUrl: value),
      keyboardType: TextInputType.url,
      validator: (value, l) {
        final uri = Uri.tryParse(value);
        final valid =
            uri != null &&
            (uri.scheme == 'http' || uri.scheme == 'https') &&
            uri.host.isNotEmpty;
        return valid ? null : l.tailscaleControlUrlInvalid;
      },
    );
  }
}

class TailscaleHostnameItem extends ConsumerWidget {
  const TailscaleHostnameItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OptionalTextItem(
      title: (l) => l.tailscaleHostname,
      placeholder: (l) => l.defaultText,
      select: (state) => state.hostname,
      write: (state, value) => state.copyWith(hostname: value),
      maxLength: 63,
      validator: (value, l) =>
          _hostnameRegExp.hasMatch(value) ? null : l.tailscaleHostnameInvalid,
    );
  }
}

class TailscaleEphemeralItem extends ConsumerWidget {
  const TailscaleEphemeralItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleEphemeral,
      select: (state) => state.ephemeral,
      write: (state, value) => state.copyWith(ephemeral: value),
    );
  }
}

class TailscaleAcceptRoutesItem extends ConsumerWidget {
  const TailscaleAcceptRoutesItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleAcceptRoutes,
      select: (state) => state.acceptRoutes,
      write: (state, value) => state.copyWith(acceptRoutes: value),
    );
  }
}

class TailscaleTransportItem extends ConsumerWidget {
  const TailscaleTransportItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    return ConfigOptionsItem<TailscaleTransport>(
      title: (l) => l.tailscaleTransport,
      subtitle: (l) => l.tailscaleTransportDesc,
      options: TailscaleTransport.values,
      textBuilder: (transport) => switch (transport) {
        TailscaleTransport.auto => appLocalizations.tailscaleTransportAuto,
        TailscaleTransport.tcp => appLocalizations.tailscaleTransportDerp,
        TailscaleTransport.websocket =>
          appLocalizations.tailscaleTransportWebSocket,
      },
      selector: tailscaleSettingProvider.select((state) => state.transport),
      onChanged: _tailscaleWriter(
        (state, value) => state.copyWith(transport: value),
      ),
    );
  }
}

class TailscaleViaProxyItem extends ConsumerWidget {
  const TailscaleViaProxyItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleViaProxy,
      select: (state) => state.viaProxy,
      write: (state, value) => state.copyWith(viaProxy: value),
      subtitle: (l) => l.tailscaleViaProxyDesc,
    );
  }
}

class TailscaleDialerProxyItem extends ConsumerWidget {
  const TailscaleDialerProxyItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OptionalTextItem(
      title: (l) => l.tailscaleDialerProxy,
      desc: (l) => l.tailscaleDialerProxyDesc,
      placeholder: (l) => 'PROXY',
      select: (state) => state.dialerProxy,
      write: (state, value) => state.copyWith(dialerProxy: value),
      maxLength: TextInputLimits.name,
    );
  }
}

class TailscaleUdpItem extends ConsumerWidget {
  const TailscaleUdpItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleUdp,
      select: (state) => state.udp,
      write: (state, value) => state.copyWith(udp: value),
    );
  }
}

class TailscaleExitNodeItem extends ConsumerWidget {
  const TailscaleExitNodeItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OptionalTextItem(
      title: (l) => l.tailscaleExitNode,
      placeholder: (l) => l.defaultText,
      select: (state) => state.exitNode,
      write: (state, value) => state.copyWith(exitNode: value),
      maxLength: TextInputLimits.domain,
    );
  }
}

class TailscaleExitNodeAllowLanItem extends ConsumerWidget {
  const TailscaleExitNodeAllowLanItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleExitNodeAllowLan,
      select: (state) => state.exitNodeAllowLanAccess,
      write: (state, value) => state.copyWith(
        exitNodeAllowLanAccess: value,
      ),
    );
  }
}

class TailscaleDnsItem extends ConsumerWidget {
  const TailscaleDnsItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _tailscaleToggle(
      title: (l) => l.tailscaleDns,
      subtitle: (l) => l.tailscaleDnsDesc,
      select: (state) => state.dns,
      write: (state, value) => state.copyWith(dns: value),
    );
  }
}

class TailscaleRouteAddressItem extends ConsumerWidget {
  const TailscaleRouteAddressItem({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ConfigListEditItem(
      title: (l) => l.tailscaleRouteAddressTs,
      subtitle: (l) => l.tailscaleRouteAddressDesc,
      itemMaxLength: TextInputLimits.cidr,
      selector: tailscaleSettingProvider.select((state) => state.routeAddress),
      onChanged: _tailscaleWriter(
        (state, value) => state.copyWith(routeAddress: value),
      ),
    );
  }
}
