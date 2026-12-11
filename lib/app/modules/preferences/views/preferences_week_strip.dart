// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';

/// The WEEK STARTS strip: seven day dots and their weekday initials, in the
/// draft week's order, with today's initial in ink.
class PreferencesWeekStrip extends StatelessWidget {
  const PreferencesWeekStrip({super.key, required this.controller});

  final PreferencesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final keys = controller.weekDayKeys;
    final todayIndex = controller.weekTodayIndex;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          for (final (index, key) in keys.indexed)
            SizedBox(
              width: 20,
              child: Column(
                spacing: TdSize.sp4,
                children: [
                  TdDot(kind: _kind(controller.bandFor(key))),
                  Text(
                    _letter(key),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: index == todayIndex ? colors.ink : colors.dim,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static DotKind _kind(ReadinessBand? band) => switch (band) {
    ReadinessBand.good => DotKind.good,
    ReadinessBand.fair => DotKind.fair,
    ReadinessBand.low => DotKind.low,
    null => DotKind.empty,
  };

  static String _letter(String dayKey) {
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    try {
      return names[dayKeyToDate(dayKey).weekday - 1];
    } on FormatException {
      return '';
    }
  }
}
