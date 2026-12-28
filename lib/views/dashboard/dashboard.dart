import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'edit.dart';
import 'layout.dart';
import 'style.dart';
import 'widget_registry.dart';
import 'widgets/core_status_button.dart';
import 'widgets/widgets.dart';

// Narrower columns leave the service grid's cells too tight for a status, so
// the grid takes the memory card's column instead.
const _memoryColumnMin = 290.0;

const _maxColumnWidth = 440.0;

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key, this.platform});

  /// The host's platform when null.
  final SupportPlatform? platform;

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  var _editing = false;
  final _cardKeys = <DashboardWidget, GlobalKey>{};

  void _setEditing(bool editing) {
    setState(() => _editing = editing);
  }

  GlobalKey _cardKeyOf(DashboardWidget widget) =>
      _cardKeys.putIfAbsent(widget, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final platform = widget.platform ?? SupportPlatform.currentPlatform;
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    const editable = true;
    final editing = _editing;
    final gap = cardSpacingOf(context, ref.watch(viewModeProvider));
    final appLocalizations = context.appLocalizations;
    return CommonScaffold(
      backgroundColor: DashboardColors.of(context).page,
      title: editing
          ? appLocalizations.editDashboard
          : appLocalizations.dashboard,
      backAction: editing ? () => _setEditing(false) : null,
      actions: [if (!editing && coreLib == null) const CoreStatusButton()],
      confirmationAction: editing
          ? IconButtonData(
              glyph: AppGlyphs.check,
              tooltip: appLocalizations.done,
              onPressed: () => _setEditing(false),
            )
          : null,
      iconActions: [
        if (editable && !editing)
          IconButtonData(
            glyph: AppGlyphs.edit,
            tooltip: appLocalizations.editDashboard,
            onPressed: () => _setEditing(true),
          ),
      ],
      // The providers learn a resize a frame late, too late for the cards.
      body: LayoutBuilder(
        builder: (context, constraints) {
          final room = constraints.biggest / scale;
          final layout = DashboardDensity.of(room);
          return DashboardDensityScope(
            density: layout,
            scale: scale,
            child: layout.isDesktop && !editing
                ? _DesktopDashboard(
                    platform: platform,
                    columns: dashboardColumnsOf(room.width),
                    gap: gap,
                  )
                : DashboardDensityScope(
                    // The phone editor (and its cards) also serves the desktop
                    // edit mode, so it always lays out in the mobile density.
                    density: DashboardDensity.mobile,
                    scale: scale,
                    child: _MobileDashboard(
                      platform: platform,
                      gap: gap,
                      editing: editing,
                      cardKeyOf: _cardKeyOf,
                      onDone: () => _setEditing(false),
                      includeVpnButton: layout.isDesktop,
                    ),
                  ),
          );
        },
      ),
    );
  }
}

/// Four columns of cards from the same widget list the phone edits. The
/// status card's blocks end in a switch tile, so its row is taller than the
/// old fixed height — otherwise the blocks overflow the card's bottom edge.
class _DesktopDashboard extends ConsumerWidget {
  const _DesktopDashboard({
    required this.platform,
    required this.columns,
    required this.gap,
  });

  final SupportPlatform platform;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final compact = density.isCompact;
    final scale = DashboardDensityScope.scaleOf(context);
    final base = EdgeInsetsDirectional.fromSTEB(
      16,
      MediaQuery.paddingOf(context).top,
      24,
      24 + MediaQuery.paddingOf(context).bottom,
    );
    final topHeight = (compact ? 184.0 : 192.0) + 24 * scale;
    final controlHeight = (compact ? 56 : 64) * scale;
    final middleHeight = (compact ? 152 : 176) * scale;
    final tablesHeight = connectionsTableMinHeight(density, scale);
    final saved = ref.watch(
      dashboardStateProvider.select((state) => state.dashboardWidgets),
    );
    final widgets = [
      for (final widget in saved)
        if (widget.platforms.contains(platform) &&
            widget != DashboardWidget.vpnTailscale)
          widget,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxWidth - base.horizontal - gap * (columns - 1);
        final column = math.min(room / columns, _maxColumnWidth * scale);
        final inset = (room - column * columns) / 2;
        final padding = base.copyWith(
          start: base.start + inset,
          end: base.end + inset,
        );

        final cards = <(int, double?, Widget)>[];
        for (final widget in widgets) {
          switch (widget) {
            case DashboardWidget.currentOutbound:
              cards.add((2, topHeight, const CurrentOutboundCard()));
            case DashboardWidget.networkSpeed:
              cards.add((
                2,
                topHeight,
                Row(
                  spacing: gap,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: const [
                    Expanded(
                      child: RepaintBoundary(
                        child: SpeedCard(direction: TrafficDirection.upload),
                      ),
                    ),
                    Expanded(
                      child: RepaintBoundary(
                        child: SpeedCard(direction: TrafficDirection.download),
                      ),
                    ),
                  ],
                ),
              ));
            case DashboardWidget.outboundMode:
              cards.add((2, controlHeight, const OutboundModeBar()));
            case DashboardWidget.vpnButton:
              cards.add((2, controlHeight, const VpnTile()));
            case DashboardWidget.networkTakeover:
              cards.add((
                2,
                controlHeight,
                Row(
                  spacing: gap,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: const [
                    Expanded(
                      child: NetworkTakeoverTile(TakeoverSwitch.systemProxy),
                    ),
                    Expanded(child: NetworkTakeoverTile(TakeoverSwitch.tun)),
                  ],
                ),
              ));
            case DashboardWidget.intranetIp:
              cards.add((1, middleHeight, const IntranetIpCard()));
            case DashboardWidget.profiles:
              cards.add((1, middleHeight, const ProfilesCard()));
            case DashboardWidget.serviceStatus:
              cards.add((
                column >= _memoryColumnMin * scale ? 1 : 2,
                middleHeight,
                const ServiceStatusCard(),
              ));
            case DashboardWidget.memoryInfo:
              cards.add((1, middleHeight, const MemoryInfo()));
            case DashboardWidget.tailscaleStatus:
              cards.add((2, null, const TailscaleStatusCard()));
            case DashboardWidget.connectionStats:
              cards.add((2, tablesHeight, const ConnectionsTableCard()));
            case DashboardWidget.proxyGroups:
              cards.add((2, tablesHeight, const ProxyGroupsCard()));
            case DashboardWidget.vpnTailscale:
              break;
          }
        }

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          child: _Masonry(
            spans: [for (final card in cards) math.min(card.$1, columns)],
            columns: columns,
            gap: gap,
            children: [
              for (final card in cards)
                RepaintBoundary(
                  child: card.$2 == null
                      ? card.$3
                      : SizedBox(height: card.$2, child: card.$3),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileDashboard extends ConsumerWidget {
  const _MobileDashboard({
    required this.platform,
    required this.gap,
    required this.editing,
    required this.cardKeyOf,
    required this.onDone,
    this.includeVpnButton = false,
  });

  final SupportPlatform platform;
  final double gap;
  final bool editing;
  final GlobalKey Function(DashboardWidget widget) cardKeyOf;
  final VoidCallback onDone;

  /// Desktop edit mode keeps the vpnButton card, which its grid renders as
  /// the VPN tile; the phone hides it because the status card carries the
  /// same switch.
  final bool includeVpnButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      dashboardStateProvider.select((state) => state.dashboardWidgets),
    );
    final top = MediaQuery.paddingOf(context).top + 4;
    final bottom = 16 + BottomInsetScope.of(context);
    return CustomScrollView(
      // A viewport per card lays them all out and holds the scroll end still.
      scrollCacheExtent: editing
          ? ScrollCacheExtent.viewport(DashboardWidget.values.length.toDouble())
          : null,
      slivers: [
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final side = dashboardMobileSideOf(constraints.crossAxisExtent);
            final widgets = [
              for (final widget in saved)
                if (widget.platforms.contains(platform) &&
                    widget != DashboardWidget.vpnTailscale &&
                    (includeVpnButton ||
                        widget != DashboardWidget.vpnButton))
                  widget,
            ];
            if (editing) {
              return DashboardEditor(
                platform: platform,
                widgets: widgets,
                cardKeyOf: cardKeyOf,
                padding: EdgeInsets.fromLTRB(side, top, side, bottom),
                gap: gap,
                onDone: onDone,
                includeVpnButton: includeVpnButton,
              );
            }
            return SliverPadding(
              padding: EdgeInsets.fromLTRB(side, top, side, bottom),
              // A lazy list estimates the cards it has not laid out from the
              // ones it has; cards this uneven move the scroll end as it goes.
              sliver: SliverToBoxAdapter(
                child: Column(
                  spacing: gap,
                  children: [
                    for (final widget in widgets)
                      RepaintBoundary(
                        key: cardKeyOf(widget),
                        child: widget.card,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Lays cards out in columns: every child keeps its own height and lands on
/// the shortest stretch of columns its span fits, so a tall card (the tailnet
/// peer list) no longer sets the height of its whole row.
class _Masonry extends MultiChildRenderObjectWidget {
  const _Masonry({
    required this.spans,
    required this.columns,
    required this.gap,
    required super.children,
  });

  final List<int> spans;
  final int columns;
  final double gap;

  @override
  _RenderMasonry createRenderObject(BuildContext context) =>
      _RenderMasonry(spans: spans, columns: columns, gap: gap);

  @override
  void updateRenderObject(BuildContext context, _RenderMasonry renderObject) {
    renderObject
      ..spans = spans
      ..columns = columns
      ..gap = gap;
  }
}

class _MasonryParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMasonry extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MasonryParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MasonryParentData> {
  _RenderMasonry({
    required List<int> spans,
    required int columns,
    required double gap,
  }) : _spans = spans,
       _columns = columns,
       _gap = gap;

  List<int> _spans;
  int _columns;
  double _gap;

  set spans(List<int> value) {
    if (listEquals(_spans, value)) {
      return;
    }
    _spans = value;
    markNeedsLayout();
  }

  set columns(int value) {
    if (_columns == value) {
      return;
    }
    _columns = value;
    markNeedsLayout();
  }

  set gap(double value) {
    if (_gap == value) {
      return;
    }
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MasonryParentData) {
      child.parentData = _MasonryParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final column = (width - _gap * (_columns - 1)) / _columns;
    final bottoms = List<double>.filled(_columns, 0);
    var child = firstChild;
    var index = 0;
    while (child != null) {
      final span = index < _spans.length ? _spans[index].clamp(1, _columns) : 1;
      child.layout(
        BoxConstraints.tightFor(width: column * span + _gap * (span - 1)),
        parentUsesSize: true,
      );
      var best = 0;
      var bestY = double.infinity;
      for (var start = 0; start + span <= _columns; start++) {
        var y = 0.0;
        for (var k = start; k < start + span; k++) {
          y = math.max(y, bottoms[k]);
        }
        if (y < bestY) {
          bestY = y;
          best = start;
        }
      }
      final parentData = child.parentData! as _MasonryParentData;
      parentData.offset = Offset(best * (column + _gap), bestY);
      for (var k = best; k < best + span; k++) {
        bottoms[k] = bestY + child.size.height + _gap;
      }
      child = parentData.nextSibling;
      index++;
    }
    var height = 0.0;
    for (final bottom in bottoms) {
      if (bottom > 0) {
        height = math.max(height, bottom - _gap);
      }
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
