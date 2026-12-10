// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The colour treatment of a metric tile.
enum SignalTone { normal, accent, missing }

/// The two metric tile densities.
enum SignalSize { regular, compact }

/// A metric tile with a label and a value, in a row of equal widths.
///
/// Width comes from the parent; [SignalTone.missing] always shows an em dash
/// in `dim` and outlines the tile instead of filling it.
class TdSignal extends StatelessWidget {
  const TdSignal({
    super.key,
    required this.label,
    this.value,
    this.tone = SignalTone.normal,
    this.size = SignalSize.regular,
  });

  final String label;
  final String? value;
  final SignalTone tone;
  final SignalSize size;

  static const String _missingValue = '\u2014';

  // Pen gives the compact value a 16 px line box.
  static const double _compactValueLine = 16;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final compact = size == SignalSize.compact;
    final accent = tone == SignalTone.accent;
    final missing = tone == SignalTone.missing;
    final padding = compact
        ? const EdgeInsets.fromLTRB(
            TdSize.sp8,
            TdSize.sp7,
            TdSize.sp7,
            TdSize.sp6,
          )
        : const EdgeInsets.fromLTRB(
            TdSize.sp10,
            TdSize.sp9,
            TdSize.sp1,
            TdSize.sp8,
          );

    final labelText = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: compact ? TdSize.fsTiny : TdSize.fsCaption,
        fontWeight: TdWeight.fwRegular,
        color: accent ? td.onac : td.mut,
      ),
    );
    final valueLabel = Text(
      missing ? _missingValue : value ?? '',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: compact ? TdSize.fsBodyLg : TdSize.fsValue,
        fontWeight: TdWeight.fwBold,
        color: missing ? td.dim : (accent ? td.onac : td.ink),
      ),
    );
    // Pen centres the font's natural line inside the line box; Flutter scales
    // it instead, so keep natural metrics and centre them in the 16 px slot.
    final valueText = compact
        ? SizedBox(
            height: _compactValueLine,
            width: double.infinity,
            child: Align(
              alignment: Alignment.centerLeft,
              child: OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                maxHeight: double.infinity,
                alignment: Alignment.centerLeft,
                child: valueLabel,
              ),
            ),
          )
        : valueLabel;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: compact ? TdSize.sp1 : TdSize.sp2,
      children: [labelText, valueText],
    );

    if (missing && compact) {
      return DottedBorder(
        options: RoundedRectDottedBorderOptions(
          radius: const Radius.circular(TdSize.rLg),
          strokeWidth: 1.5,
          color: td.df,
          dashPattern: const [3.0833, 3.0833],
          padding: EdgeInsets.zero,
        ),
        child: Padding(padding: padding, child: column),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: missing ? null : (accent ? td.ac : td.well),
        borderRadius: BorderRadius.circular(compact ? TdSize.rLg : TdSize.rTile),
        border: missing
            ? Border.all(
                color: td.df,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignCenter,
              )
            : null,
      ),
      child: Padding(padding: padding, child: column),
    );
  }
}
