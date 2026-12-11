// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The three pill colour treatments.
enum PillTone { accent, well, ink }

/// A small rounded chip for status, filters and small actions.
class TdPill extends StatelessWidget {
  const TdPill({
    super.key,
    required this.label,
    this.icon,
    this.tone = PillTone.accent,
    this.onTap,
    this.centered = false,
  });

  final String label;
  final IconData? icon;
  final PillTone tone;
  final VoidCallback? onTap;

  /// Centres the label when the pill is stretched to a full-width segment.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (background, foreground) = switch (tone) {
      PillTone.accent => (td.ac, td.onac),
      PillTone.well => (td.well, td.ink),
      PillTone.ink => (td.ink, td.card),
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp6,
          horizontal: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: centered
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, size: TdSize.sp13, color: foreground),
              const SizedBox(width: TdSize.sp5),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
