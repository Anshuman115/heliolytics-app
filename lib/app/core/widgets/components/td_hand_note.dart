// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// One handwritten note line: the OpenPencil `$font-hand` line for a page row, sent
/// by the server as text.
///
/// OpenPencil draws notes at five sizes: `$fs-hand` on most rows, `$fs-h2` on the
/// strap row, `$fs-h3` on the trends metric frames, the smaller
/// `$fs-value-lg` on day-detail rows and `$fs-title` on card feet.
enum TdHandNoteSize { regular, h2, h3, compact, title }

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
      TdHandNoteSize.h3 => (TdSize.fsH3, 28.0),
      TdHandNoteSize.compact => (TdSize.fsValueLg, 26.0),
      TdHandNoteSize.h2 => (TdSize.fsH2, 33.0),
      TdHandNoteSize.title => (TdSize.fsTitle, 21.0),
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
