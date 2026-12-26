// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The three pill colour treatments.
enum PillTone { accent, well, ink }

/// The five pill sizes OpenPencil draws.
enum PillSize {
  /// The filter and status chip: 6/12 padding with a 12 px label.
  regular,

  /// The in-card action with an icon, e.g. Add: 8/11 padding, 14 px icon.
  action,

  /// The small action, e.g. Retry: 7/11 padding with an 11 px label.
  compact,

  /// The status chip with a leading dot, e.g. Required: 3/8 padding, a
  /// 10 px label and a 6 px dot.
  status,

  /// The 32 px hero chip under a page's big number, e.g. Charging: 7/10
  /// padding, an 18 px icon and a 17 px label.
  hero,
}

/// A small rounded chip for status, filters and small actions.
class TdPill extends StatelessWidget {
  const TdPill({
    super.key,
    required this.label,
    this.icon,
    this.dotColor,
    this.tone = PillTone.accent,
    this.size = PillSize.regular,
    this.onTap,
    this.selected,
    this.centered = false,
    this.labelColor,
    this.fillColor,
  });

  final String label;
  final IconData? icon;

  /// Draws a small filled dot before the label, e.g. a status colour.
  final Color? dotColor;

  final PillTone tone;
  final PillSize size;
  final VoidCallback? onTap;

  /// Whether this pill is the chosen filter; null for a pill that is no choice.
  /// The chosen one draws a check, so its fill is not the only sign.
  final bool? selected;

  /// Centres the label when the pill is stretched to a full-width segment.
  final bool centered;

  /// Overrides the tone's label colour, e.g. the muted `well` pill the shared
  /// Trends frames draw for a day with no reading.
  final Color? labelColor;

  /// Overrides the tone's fill, e.g. the card chip the live map draws over
  /// its well backdrop.
  final Color? fillColor;

  static const double _dotSize = TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (background, toneForeground) = switch (tone) {
      PillTone.accent => (td.ac, td.onac),
      PillTone.well => (td.well, td.ink),
      PillTone.ink => (td.ink, td.card),
    };
    final large = tdLargeText(context);
    final foreground = labelColor ?? toneForeground;
    final icon =
        this.icon ??
        (selected == true && dotColor == null ? TdIcons.check : null);
    final vertical = switch (size) {
      PillSize.regular => TdSize.sp6,
      PillSize.action => TdSize.sp8,
      PillSize.compact => TdSize.sp7,
      PillSize.status => TdSize.sp3,
      PillSize.hero => TdSize.sp7,
    };
    final horizontal = switch (size) {
      PillSize.regular => TdSize.sp12,
      PillSize.action => TdSize.sp11,
      PillSize.compact => TdSize.sp11,
      PillSize.status => TdSize.sp8,
      PillSize.hero => TdSize.sp10,
    };
    final iconSize = switch (size) {
      PillSize.action => TdSize.sp14,
      PillSize.hero => 18.0,
      _ => TdSize.sp13,
    };
    final gap = switch (size) {
      PillSize.action => TdSize.sp4,
      PillSize.hero => TdSize.sp6,
      _ => TdSize.sp5,
    };
    final fontSize = switch (size) {
      PillSize.regular || PillSize.action => TdSize.fsSm,
      PillSize.compact => TdSize.fsCaption,
      PillSize.status => TdSize.fsXs,
      PillSize.hero => TdSize.fsTitle,
    };
    final lineHeight = switch (size) {
      PillSize.regular || PillSize.action => null,
      PillSize.compact => TdSize.sp14 / TdSize.fsCaption,
      PillSize.status => TdSize.sp13 / TdSize.fsXs,
      PillSize.hero => 17 / TdSize.fsTitle,
    };
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: vertical,
          horizontal: horizontal,
        ),
        decoration: BoxDecoration(
          color: fillColor ?? background,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: centered
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            if (dotColor != null) ...[
              Container(
                width: _dotSize,
                height: _dotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                ),
              ),
              SizedBox(width: gap),
            ],
            if (icon != null) ...[
              Icon(icon, size: iconSize, color: foreground),
              SizedBox(width: gap),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: fontSize,
                  fontWeight: TdWeight.fwBold,
                  height: lineHeight,
                  color: foreground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
