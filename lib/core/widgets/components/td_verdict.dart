// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/verdict.dart';

/// The two verdict chip sizes.
enum VerdictSize { large, small }

/// The lime answer chip next to the hero: an accent label with an arrow icon.
class TdVerdict extends StatelessWidget {
  const TdVerdict({
    super.key,
    required this.icon,
    required this.label,
    this.size = VerdictSize.large,
  });

  final IconData icon;
  final String label;
  final VerdictSize size;

  /// The arrow OpenPencil draws beside a verdict on the recovery screens:
  /// up for Push and Train, down for Easy and Rest. Today draws Rest with a
  /// moon instead and keeps its own icon.
  static IconData arrowFor(Verdict verdict) => switch (verdict) {
    Verdict.push || Verdict.train => TdIcons.arrowUpRight,
    Verdict.easy || Verdict.rest => TdIcons.arrowDownRight,
  };

  // OpenPencil sizes the chip from the label's line box: 42 inside 64, 17 inside 28.
  static const double _largeHeight = 64;
  static const double _smallHeight = 28;
  static const double _largeLine = 42;
  static const double _smallLine = 17;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final large = size == VerdictSize.large;
    final fontSize = large ? TdSize.fsVerdict : TdSize.fsTitle;
    return Container(
      constraints: BoxConstraints(
        minHeight: large ? _largeHeight : _smallHeight,
      ),
      padding: large
          ? const EdgeInsets.fromLTRB(
              TdSize.sp12,
              TdSize.sp10,
              TdSize.sp16,
              TdSize.sp12,
            )
          : const EdgeInsets.fromLTRB(
              TdSize.sp8,
              TdSize.sp5,
              TdSize.sp10,
              TdSize.sp6,
            ),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(large ? TdSize.rChip : TdSize.rLg),
      ),
      // A word wider than the card at a large text size shrinks to fit it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: large ? TdSize.sp28 : TdSize.sp15, color: td.onac),
            SizedBox(width: large ? TdSize.sp6 : TdSize.sp4),
            // OpenPencil centres the font's natural line inside the line box;
            // Flutter scales it instead, so keep natural metrics and centre
            // them here.
            SizedBox(
              height: tdScaledLine(
                context,
                line: large ? _largeLine : _smallLine,
                fontSize: fontSize,
              ),
              child: Center(
                child: OverflowBox(
                  fit: OverflowBoxFit.deferToChild,
                  maxHeight: double.infinity,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: fontSize,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                      letterSpacing: large ? -1.2 : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
