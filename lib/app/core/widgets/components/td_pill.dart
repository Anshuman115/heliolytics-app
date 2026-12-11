// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The three pill colour treatments.
enum PillTone { accent, well, ink }

/// The four pill sizes Pen draws.
enum PillSize {
  /// The filter and status chip: 6/12 padding with a 12 px label.
  regular,

  /// The 32 px chip beside a hero number: 7/12 padding, a 16 px icon and a
  /// 14 px label.
  hero,

  /// The in-card action with an icon, e.g. Add: 8/11 padding, 14 px icon.
  action,

  /// The small action, e.g. Retry: 7/11 padding with an 11 px label.
  compact,

  /// The status chip with a leading dot, e.g. Required: 3/8 padding, a
  /// 10 px label and a 6 px dot.
  status,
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
    this.centered = false,
    this.labelColor,
    this.fillColor,
    this.borderColor,
  });

  final String label;
  final IconData? icon;

  /// Draws a small filled dot before the label, e.g. a status colour.
  final Color? dotColor;

  final PillTone tone;
  final PillSize size;
  final VoidCallback? onTap;

  /// Centres the label when the pill is stretched to a full-width segment.
  final bool centered;

  /// Overrides the tone's label colour, e.g. the muted `well` pill the shared
  /// Trends frames draw for a day with no reading.
  final Color? labelColor;

  /// Overrides the tone's fill, e.g. the card chip the live map draws over
  /// its well backdrop.
  final Color? fillColor;

  /// Draws a 1 px outline instead of relying on the fill, e.g. a state chip
  /// with no reading.
  final Color? borderColor;

  static const double _dotSize = TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (background, toneForeground) = switch (tone) {
      PillTone.accent => (td.ac, td.onac),
      PillTone.well => (td.well, td.ink),
      PillTone.ink => (td.ink, td.card),
    };
    final foreground = labelColor ?? toneForeground;
    final vertical = switch (size) {
      PillSize.regular => TdSize.sp6,
      PillSize.hero => TdSize.sp7,
      PillSize.action => TdSize.sp8,
      PillSize.compact => TdSize.sp7,
      PillSize.status => TdSize.sp3,
    };
    final horizontal = switch (size) {
      PillSize.regular => TdSize.sp12,
      PillSize.hero => TdSize.sp12,
      PillSize.action => TdSize.sp11,
      PillSize.compact => TdSize.sp11,
      PillSize.status => TdSize.sp8,
    };
    final iconSize = switch (size) {
      PillSize.action => TdSize.sp14,
      PillSize.hero => TdSize.sp16,
      _ => TdSize.sp13,
    };
    final gap = size == PillSize.action ? TdSize.sp4 : TdSize.sp5;
    final fontSize = switch (size) {
      PillSize.regular || PillSize.action => TdSize.fsSm,
      PillSize.hero => TdSize.fsBody,
      PillSize.compact => TdSize.fsCaption,
      PillSize.status => TdSize.fsXs,
    };
    final lineHeight = switch (size) {
      PillSize.regular || PillSize.action => null,
      PillSize.hero => 18 / TdSize.fsBody,
      PillSize.compact => TdSize.sp14 / TdSize.fsCaption,
      PillSize.status => TdSize.sp13 / TdSize.fsXs,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: vertical,
          horizontal: horizontal,
        ),
        decoration: BoxDecoration(
          color: borderColor == null ? (fillColor ?? background) : fillColor,
          border: borderColor == null ? null : Border.all(color: borderColor!),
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
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: fontSize,
                fontWeight: TdWeight.fwBold,
                height: lineHeight,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
