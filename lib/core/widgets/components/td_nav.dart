// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// The four destinations of the bottom nav.
enum NavTab { today, trends, ask, you }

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

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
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
                    Container(
                      width: _chipWidth,
                      height: _chipHeight,
                      alignment: Alignment.center,
                      decoration: tab == active
                          ? BoxDecoration(
                              color: colors.navon,
                              borderRadius: BorderRadius.circular(
                                TdSize.rChip,
                              ),
                            )
                          : null,
                      child: Icon(
                        _iconFor(tab),
                        size: _iconSize,
                        color: tab == active ? colors.ac : colors.nav,
                      ),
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
