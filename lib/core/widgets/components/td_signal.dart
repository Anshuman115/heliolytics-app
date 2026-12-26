// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';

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
    this.faded = false,
    this.roomy = false,
    this.outlineColor,
  });

  final String label;
  final String? value;
  final SignalTone tone;
  final SignalSize size;

  /// Draws the value in `dim`: the stale page shows readings it cannot vouch
  /// for without hiding them.
  final bool faded;

  /// Compact tile with the roomier 11 px top and 10 px bottom padding that the
  /// Today Body card draws (49 px tile).
  final bool roomy;

  /// Draws [SignalTone.missing] as a solid 1 px outline in this colour, in
  /// place of the dashed edge the component draws by default.
  final Color? outlineColor;

  static const String _missingValue = '\u2014';

  // OpenPencil gives the compact value a 16 px line box.
  static const double _compactValueLine = 16;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final compact = size == SignalSize.compact;
    final accent = tone == SignalTone.accent;
    final missing = tone == SignalTone.missing;
    final padding = compact
        ? EdgeInsets.fromLTRB(
            TdSize.sp8,
            roomy ? TdSize.sp11 : TdSize.sp7,
            TdSize.sp7,
            roomy ? TdSize.sp10 : TdSize.sp6,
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
        color: missing ? td.dim : (accent ? td.onac : (faded ? td.dim : td.ink)),
      ),
    );
    // OpenPencil centres the font's natural line inside the line box; Flutter scales
    // it instead, so keep natural metrics and centre them in the slot.
    final valueText = compact
        ? SizedBox(
            height: tdScaledLine(
              context,
              line: _compactValueLine,
              fontSize: TdSize.fsBodyLg,
            ),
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

    if (missing && compact && outlineColor != null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TdSize.rLg),
          border: Border.all(
            color: outlineColor!,
            width: 1,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        child: Padding(padding: padding, child: column),
      );
    }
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
