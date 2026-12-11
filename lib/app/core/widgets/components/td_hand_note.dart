// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// One handwritten note line: the Pen `$font-hand` line for a page row, sent
/// by the server as text.
///
/// Pen draws notes at three sizes: `$fs-hand` on most rows, the smaller
/// `$fs-value-lg` on day-detail rows, and `$fs-h2` on the strap row.
enum TdHandNoteSize { regular, compact, heading }

class TdHandNote extends StatelessWidget {
  const TdHandNote(
    this.text, {
    super.key,
    this.size = TdHandNoteSize.regular,
  });

  final String text;
  final TdHandNoteSize size;

  @override
  Widget build(BuildContext context) {
    final (fontSize, lineHeight) = switch (size) {
      TdHandNoteSize.regular => (TdSize.fsHand, 30.0),
      TdHandNoteSize.compact => (TdSize.fsValueLg, 26.0),
      TdHandNoteSize.heading => (TdSize.fsH2, 33.0),
    };
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: fontSize,
        fontWeight: TdWeight.fwSemibold,
        color: context.td.acx,
        height: lineHeight / fontSize,
      ),
    );
  }
}
