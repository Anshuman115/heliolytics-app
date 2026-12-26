// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_cards.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_sheet.dart';

import '../support/component_harness.dart';

/// A box with a colour and no child takes no height in a row that does not
/// stretch it, so it is laid out and never seen.
void main() {
  setUpAll(loadOpenPencilFonts);

  final bars = <String, Widget>{
    'the heart zone scale': const HrZonesScale(
      model: HrZoneModel(maxHr: 190, startsPct: defaultZoneStartsPct),
      changed: [false, false, false, false, false],
    ),
    'the dashes of a missing night': const NightDashes(
      count: 4,
      height: 12,
      radius: 4,
    ),
    'the load info scale': WorkoutLoadInfoSheet(effect: 3.4, onClose: () {}),
  };

  for (final MapEntry(key: name, value: widget) in bars.entries) {
    testWidgets('$name draws every bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 360,
              child: themed(TdMode.dark, TdDayState.on, widget),
            ),
          ),
        ),
      );

      final painted = find.descendant(
        of: find.byWidget(widget),
        matching: find.byWidgetPredicate(
          (box) => box is ColoredBox || box is DecoratedBox,
        ),
      );
      expect(painted, findsWidgets);
      for (final box in painted.evaluate()) {
        expect(box.size!.height, greaterThan(0), reason: '${box.widget}');
      }
    });
  }
}
