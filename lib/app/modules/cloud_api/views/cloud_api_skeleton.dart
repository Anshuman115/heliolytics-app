// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The loading state: OpenPencil's grey field bars, rules and dot row.
class CloudApiSkeleton extends StatelessWidget {
  const CloudApiSkeleton({super.key});

  static const int _dotCount = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar({
      required double height,
      double? width,
      required BorderRadius radius,
    }) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: colors.well, borderRadius: radius),
    );
    Widget field() => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: bar(
            height: 10,
            width: 72,
            radius: BorderRadius.circular(TdSize.rPill),
          ),
        ),
        bar(height: 26, radius: BorderRadius.circular(8)),
        Container(height: 1, color: colors.line),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp18,
          children: [field(), field()],
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            for (var index = 0; index < _dotCount; index++)
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: colors.dl,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
