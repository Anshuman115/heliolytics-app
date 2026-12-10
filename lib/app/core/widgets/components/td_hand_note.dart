// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// One handwritten note line: the Pen `$font-hand` line for a page row, sent
/// by the server as text.
class TdHandNote extends StatelessWidget {
  const TdHandNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontHand,
      fontSize: TdSize.fsHand,
      fontWeight: TdWeight.fwSemibold,
      color: context.td.acx,
      height: 30 / TdSize.fsHand,
    ),
  );
}
