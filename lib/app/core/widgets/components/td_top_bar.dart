// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The ten Top bar layouts OpenPencil draws.
enum TopBarKind {
  tab,
  today,
  trends,
  trendsEntries,
  todayBell,
  dayStart,
  eveningPlan,
  todayEdit,
  todayBellEdit,
  youSettings,
}

/// The title row at the top of a screen.
///
/// The title sits on the left; the right-hand group is that screen's entries
/// and the sync dot with its status text. The width comes from the parent.
class TdTopBar extends StatelessWidget {
  const TdTopBar({
    super.key,
    required this.kind,
    required this.title,
    required this.status,
    this.statusMuted = false,
    this.statusDotColor,
    this.statusColor,
    this.onBell,
    this.onStart,
    this.onPlan,
    this.onTag,
    this.onEdit,
    this.onSettings,
    this.onRecaps,
    this.onBoard,
    this.onTagInsights,
    this.onInfo,
    this.onStatus,
    this.onPreviousDay,
    this.onNextDay,
  });

  /// Draws a ‹ before the title that moves one day back. Null draws no arrows.
  final VoidCallback? onPreviousDay;

  /// Draws a › after the title that moves one day forward; null with
  /// [onPreviousDay] set draws it dimmed (today has no next day).
  final VoidCallback? onNextDay;

  final TopBarKind kind;
  final String title;
  final String status;

  /// Draws the 8 px sync dot in `df` instead of `ink`.
  final bool statusMuted;

  /// Overrides the sync dot's colour, e.g. `ac` for an error or `dim` for a
  /// loading screen. Null keeps the [statusMuted] behaviour.
  final Color? statusDotColor;

  /// Overrides the status text's colour, e.g. `acx` for the offline and low
  /// battery edges. Null keeps it `ink`.
  final Color? statusColor;

  final VoidCallback? onBell;
  final VoidCallback? onStart;
  final VoidCallback? onPlan;
  final VoidCallback? onTag;
  final VoidCallback? onEdit;
  final VoidCallback? onSettings;
  final VoidCallback? onRecaps;
  final VoidCallback? onBoard;
  final VoidCallback? onTagInsights;
  final VoidCallback? onInfo;

  /// Opens the page behind the status chip when set, e.g. Today's strap chip.
  final VoidCallback? onStatus;

  static const double _iconSize = 16;
  static const double _dotSize = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp4, TdSize.sp6, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [_titleGroup(colors), _rightGroup(colors)],
      ),
    );
  }

  static const double _dayArrowSize = 16;

  Widget _titleGroup(TdColors colors) {
    final text = Text(
      title,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsTitleSm,
        fontWeight: TdWeight.fwBold,
        color: colors.ink,
      ),
    );
    final previous = onPreviousDay;
    if (previous == null) return text;
    return _row([
      _tap(
        previous,
        Icon(TdIcons.chevronLeft, size: _dayArrowSize, color: colors.mut),
      ),
      text,
      _tap(
        onNextDay,
        Icon(
          TdIcons.chevronRight,
          size: _dayArrowSize,
          color: onNextDay == null ? colors.dim : colors.mut,
        ),
      ),
    ], TdSize.sp6);
  }

  Widget _rightGroup(TdColors colors) {
    final status = _statusLine(colors);
    return switch (kind) {
      TopBarKind.tab => status,
      TopBarKind.today => _row([
        _tap(onBell, Icon(TdIcons.bell, size: 17, color: colors.ink)),
        status,
      ], TdSize.sp12),
      TopBarKind.trends => _row([
        status,
        _tap(onInfo, Icon(TdIcons.info, size: _iconSize, color: colors.mut)),
      ], TdSize.sp6),
      // Every entry of this kind is drawn only with its callback, so the bar
      // never shows an icon that does nothing.
      TopBarKind.trendsEntries => _row([
        if (onRecaps != null)
          _entry(
            colors,
            icon: TdIcons.calendarDays,
            size: 30,
            radius: TdSize.rPill,
            onTap: onRecaps,
          ),
        if (onBoard != null)
          _entry(
            colors,
            icon: TdIcons.layoutGrid,
            size: 30,
            radius: TdSize.rPill,
            onTap: onBoard,
          ),
        status,
        if (onInfo != null)
          _tap(onInfo, Icon(TdIcons.info, size: _iconSize, color: colors.mut)),
        if (onTagInsights != null)
          _entry(
            colors,
            icon: TdIcons.tags,
            size: 28,
            radius: TdSize.rTile,
            onTap: onTagInsights,
          ),
      ], TdSize.sp6),
      TopBarKind.todayBell => _row([
        _entry(
          colors,
          icon: TdIcons.bell,
          size: 32,
          radius: TdSize.rXl,
          onTap: onBell,
        ),
        status,
      ], TdSize.sp6),
      TopBarKind.dayStart => _row([
        _pill(
          colors,
          label: 'Start',
          fill: colors.ac,
          color: colors.onac,
          onTap: onStart,
        ),
        status,
      ], TdSize.sp6),
      TopBarKind.eveningPlan => _row([
        _entry(
          colors,
          icon: TdIcons.bell,
          size: 32,
          radius: TdSize.rXl,
          onTap: onBell,
        ),
        status,
        _pill(
          colors,
          label: 'Plan',
          fill: colors.ac,
          color: colors.onac,
          onTap: onPlan,
        ),
      ], TdSize.sp6),
      TopBarKind.todayEdit => _row([
        _entry(
          colors,
          icon: TdIcons.bell,
          size: 32,
          radius: TdSize.rXl,
          onTap: onBell,
        ),
        status,
        _pill(
          colors,
          label: '+ tag',
          fill: colors.well,
          color: colors.ink,
          onTap: onTag,
        ),
        _pill(
          colors,
          label: 'Edit',
          fill: colors.well,
          color: colors.ink,
          onTap: onEdit,
        ),
      ], TdSize.sp6),
      TopBarKind.todayBellEdit => _row([
        _entry(
          colors,
          icon: TdIcons.bell,
          size: 32,
          radius: TdSize.rXl,
          onTap: onBell,
        ),
        status,
        _pill(
          colors,
          label: 'Edit',
          fill: colors.well,
          color: colors.ink,
          onTap: onEdit,
        ),
      ], TdSize.sp6),
      TopBarKind.youSettings => _row([
        _entry(
          colors,
          icon: TdIcons.settings,
          size: 32,
          radius: TdSize.rXl,
          onTap: onSettings,
        ),
        status,
      ], TdSize.sp6),
    };
  }

  /// The sync dot and its label; a tap when the page gives the chip one.
  Widget _statusLine(TdColors colors) {
    final line = _row([_dot(colors), _statusText(colors)], TdSize.sp6);
    final tap = onStatus;
    if (tap == null) return line;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: line,
    );
  }

  Widget _row(List<Widget> children, double gap) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    spacing: gap,
    children: children,
  );

  Widget _dot(TdColors colors) => Container(
    width: _dotSize,
    height: _dotSize,
    decoration: BoxDecoration(
      color: statusDotColor ?? (statusMuted ? colors.df : colors.ink),
      shape: BoxShape.circle,
    ),
  );

  Widget _statusText(TdColors colors) => Text(
    status,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsLabel,
      fontWeight: TdWeight.fwMedium,
      color: statusColor ?? colors.ink,
    ),
  );

  Widget _entry(
    TdColors colors, {
    required IconData icon,
    required double size,
    required double radius,
    VoidCallback? onTap,
  }) => _tap(
    onTap,
    Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: _iconSize, color: colors.ink),
    ),
  );

  Widget _pill(
    TdColors colors, {
    required String label,
    required Color fill,
    required Color color,
    VoidCallback? onTap,
  }) => _tap(
    onTap,
    Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: color,
        ),
      ),
    ),
  );

  Widget _tap(VoidCallback? onTap, Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: child,
  );
}
