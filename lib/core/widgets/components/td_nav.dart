// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The four destinations of the bottom nav.
enum NavTab { today, trends, ask, you }

/// Moves the chip of every [TdNav] below it when the shell changes [selected].
///
/// Each tab page draws its own nav with its own fixed tab, so no nav sees the
/// change itself; they all draw the fills this keeps.
class TdNavScope extends StatefulWidget {
  const TdNavScope({super.key, required this.selected, required this.child});

  final NavTab selected;
  final Widget child;

  @override
  State<TdNavScope> createState() => _TdNavScopeState();
}

class _TdNavScopeState extends State<TdNavScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move;

  /// How full each tab's chip was when [TdNavScope.selected] last changed.
  late List<double> _from;

  @override
  void initState() {
    super.initState();
    _move = AnimationController(vsync: this, value: 1);
    _from = [
      for (final tab in NavTab.values) tab == widget.selected ? 1 : 0,
    ];
  }

  @override
  void didUpdateWidget(TdNavScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    _from = [
      for (final tab in NavTab.values) _fillTo(oldWidget.selected, tab),
    ];
    _move.duration = tdMotion(context, const Duration(milliseconds: 150));
    unawaited(_move.forward(from: 0));
  }

  double _fillTo(NavTab selected, NavTab tab) => lerpDouble(
    _from[tab.index],
    tab == selected ? 1 : 0,
    Curves.easeOut.transform(_move.value),
  )!;

  double fillOf(NavTab tab) => _fillTo(widget.selected, tab);

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _NavFills(state: this, child: widget.child);
}

class _NavFills extends InheritedWidget {
  const _NavFills({required this.state, required super.child});

  final _TdNavScopeState state;

  @override
  bool updateShouldNotify(_NavFills oldWidget) => false;
}

/// The bottom nav bar: four named tabs on a 54 high bar.
///
/// The width comes from the parent. The active tab is a `navon` chip with an
/// `ac` icon over an `ink` name; the others show their `nav` icon over a
/// `mut` name.
class TdNav extends StatelessWidget {
  const TdNav({super.key, this.active, this.onTap});

  /// The selected tab, or null for the `none` variant.
  final NavTab? active;

  final ValueChanged<NavTab>? onTap;

  static const double _barHeight = 54;
  static const double _tabWidth = 72;
  static const double _chipWidth = 52;
  static const double _chipHeight = 32;
  static const double _iconSize = 22;

  /// The most the names grow, so they stay inside the bar.
  static const double _maxTextScale = 1.3;

  static IconData _iconFor(NavTab tab) => switch (tab) {
    NavTab.today => TdIcons.house,
    NavTab.trends => TdIcons.grip,
    NavTab.ask => TdIcons.messagesSquare,
    NavTab.you => TdIcons.user,
  };

  static String _nameFor(NavTab tab) => switch (tab) {
    NavTab.today => 'Today',
    NavTab.trends => 'Trends',
    NavTab.ask => 'Ask',
    NavTab.you => 'You',
  };

  /// The tab's icon on its chip, whose fill fades in over [fill] 0 to 1.
  Widget _chip(TdColors colors, NavTab tab, double fill) => Container(
    width: _chipWidth,
    height: _chipHeight,
    alignment: Alignment.center,
    decoration: fill == 0
        ? null
        : BoxDecoration(
            color: colors.navon.withValues(alpha: colors.navon.a * fill),
            borderRadius: BorderRadius.circular(TdSize.rChip),
          ),
    child: Icon(
      _iconFor(tab),
      size: _iconSize,
      color: tab == active ? colors.ac : colors.nav,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final fills = active == null
        ? null
        : context.getInheritedWidgetOfExactType<_NavFills>()?.state;
    return SizedBox(
      height: _barHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final tab in NavTab.values)
            TdTap(
              onTap: onTap == null ? null : () => onTap!(tab),
              selected: tab == active,
              child: SizedBox(
                width: _tabWidth,
                height: _barHeight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp2,
                  children: [
                    if (fills == null)
                      _chip(colors, tab, tab == active ? 1 : 0)
                    else
                      ListenableBuilder(
                        listenable: fills._move,
                        builder: (_, _) =>
                            _chip(colors, tab, fills.fillOf(tab)),
                      ),
                    Text(
                      _nameFor(tab),
                      maxLines: 1,
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: _maxTextScale),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: tab == active
                            ? TdWeight.fwBold
                            : TdWeight.fwMedium,
                        height: 14 / TdSize.fsCaption,
                        color: tab == active ? colors.ink : colors.mut,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
