// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// The three destinations of the bottom nav.
enum NavTab { today, trends, you }

/// The bottom nav bar: three 52 x 40 tabs on a 54 high bar.
///
/// The width comes from the parent. The active tab is a `navon` chip with an
/// `ac` icon; the others show their `nav` icon.
class TdNav extends StatelessWidget {
  const TdNav({super.key, this.active, this.onTap});

  /// The selected tab, or null for the `none` variant.
  final NavTab? active;

  final ValueChanged<NavTab>? onTap;

  static const double _barHeight = 54;
  static const double _tabWidth = 52;
  static const double _tabHeight = 40;
  static const double _iconSize = 22;

  static IconData _iconFor(NavTab tab) => switch (tab) {
    NavTab.today => TdIcons.house,
    NavTab.trends => TdIcons.grip,
    NavTab.you => TdIcons.user,
  };

  /// What a screen reader calls each icon.
  static String _nameFor(NavTab tab) => switch (tab) {
    NavTab.today => 'Today',
    NavTab.trends => 'Trends',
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
              label: tab == active
                  ? '${_nameFor(tab)}, selected'
                  : _nameFor(tab),
              child: Container(
                width: _tabWidth,
                height: _tabHeight,
                alignment: Alignment.center,
                decoration: tab == active
                    ? BoxDecoration(
                        color: colors.navon,
                        borderRadius: BorderRadius.circular(TdSize.rChip),
                      )
                    : null,
                child: Icon(
                  _iconFor(tab),
                  size: _iconSize,
                  color: tab == active ? colors.ac : colors.nav,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
