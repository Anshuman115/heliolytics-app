// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// The Top bar layouts.
enum TopBarKind {
  tab,
  trends,
  trendsEntries,
  dayStart,
  eveningPlan,
  todayEdit,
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
    this.statusIcon,
    this.statusIconColor,
    this.onToday,
    this.onStart,
    this.onPlan,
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
  /// [onPreviousDay] set draws it dimmed and disabled (today has no next day).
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

  /// Replaces the sync dot, e.g. the battery beside the strap's level.
  final IconData? statusIcon;

  /// Overrides the status icon's colour alone; null follows the text.
  final Color? statusIconColor;

  /// Draws the Back to today pill before the status; set only on another day.
  final VoidCallback? onToday;

  /// The tap of the [TopBarKind.dayStart] Start workout pill.
  final VoidCallback? onStart;
  final VoidCallback? onPlan;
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

  /// The most the text grows on a bar with a long pill, so the title and the
  /// pills still share a 360 dp row.
  static const double _maxTextScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp4, TdSize.sp6, 0),
      // Large text, or the Back to today pill on a narrow phone, moves the
      // right group under the title once they no longer share a line, so the
      // status never shrinks to nothing.
      child: tdLargeText(context) || onToday != null
          ? SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TdSize.sp6,
                runSpacing: TdSize.sp4,
                children: [_titleGroup(colors), _rightGroup(colors)],
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _titleGroup(colors),
                Flexible(child: _rightGroup(colors)),
              ],
            ),
    );
    if (onStart == null && onToday == null) return bar;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: bar,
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
        label: 'Previous day',
      ),
      text,
      _tap(
        onNextDay,
        Icon(
          TdIcons.chevronRight,
          size: _dayArrowSize,
          color: onNextDay == null ? colors.dim : colors.mut,
        ),
        label: 'Next day',
        control: true,
      ),
    ], TdSize.sp6);
  }

  Widget _rightGroup(TdColors colors) {
    final status = Flexible(child: _statusLine(colors));
    return switch (kind) {
      TopBarKind.tab => _row([
        if (onToday != null) _todayPill(colors),
        status,
      ], TdSize.sp10),
      TopBarKind.trends => _row([
        status,
        if (onInfo != null) _info(colors),
      ], TdSize.sp6),
      // Every entry of this kind is drawn only with its callback, so the bar
      // never shows an icon that does nothing.
      TopBarKind.trendsEntries => _row([
        if (onRecaps != null)
          _entry(
            colors,
            icon: TdIcons.calendarDays,
            label: 'Recaps',
            size: 30,
            radius: TdSize.rPill,
            onTap: onRecaps,
          ),
        if (onBoard != null)
          _entry(
            colors,
            icon: TdIcons.layoutGrid,
            label: 'All metrics',
            size: 30,
            radius: TdSize.rPill,
            onTap: onBoard,
          ),
        status,
        if (onInfo != null) _info(colors),
        if (onTagInsights != null)
          _entry(
            colors,
            icon: TdIcons.tags,
            label: 'Tag insights',
            size: 28,
            radius: TdSize.rTile,
            onTap: onTagInsights,
          ),
      ], TdSize.sp6),
      TopBarKind.dayStart => _row([
        _pill(
          colors,
          label: 'Start workout',
          fill: colors.ac,
          color: colors.onac,
          onTap: onStart,
        ),
        status,
      ], TdSize.sp6),
      TopBarKind.eveningPlan => _row([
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
        if (onToday != null) _todayPill(colors),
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
          label: 'Settings',
          size: 32,
          radius: TdSize.rXl,
          onTap: onSettings,
        ),
        status,
      ], TdSize.sp6),
    };
  }

  Widget _todayPill(TdColors colors) => _pill(
    colors,
    label: 'Back to today',
    fill: colors.well,
    color: colors.ink,
    onTap: onToday,
  );

  /// The sync dot or icon and its label; a tap when the page gives the chip
  /// one.
  Widget _statusLine(TdColors colors) {
    final icon = statusIcon;
    final line = _row([
      if (icon == null)
        _dot(colors)
      else
        Icon(
          icon,
          size: 18,
          color: statusIconColor ?? statusColor ?? colors.ink,
        ),
      Flexible(child: _statusText(colors)),
    ], TdSize.sp6);
    final tap = onStatus;
    if (tap == null) return line;
    return TdTap(onTap: tap, child: line);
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
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsLabel,
      fontWeight: TdWeight.fwMedium,
      color: statusColor ?? colors.ink,
    ),
  );

  Widget _info(TdColors colors) => _tap(
    onInfo,
    Icon(TdIcons.info, size: _iconSize, color: colors.mut),
    label: 'About this page',
  );

  Widget _entry(
    TdColors colors, {
    required IconData icon,
    required String label,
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
    label: label,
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

  Widget _tap(
    VoidCallback? onTap,
    Widget child, {
    String? label,
    bool control = false,
  }) => TdTap(label: label, control: control, onTap: onTap, child: child);
}
