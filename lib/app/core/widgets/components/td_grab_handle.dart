// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The 40 x 4 bar at the top of a bottom sheet.
class TdGrabHandle extends StatelessWidget {
  const TdGrabHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: context.td.line,
        borderRadius: BorderRadius.circular(TdSize.rBar),
      ),
    );
  }
}
