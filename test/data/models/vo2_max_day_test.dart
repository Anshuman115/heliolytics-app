import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/vo2_max_day.dart';

void main() {
  test('reads each source by its wire name', () {
    for (final (wire, origin) in const [
      ('strap_workout', Vo2MaxOrigin.strapWorkout),
      ('strap_last_valid', Vo2MaxOrigin.strapLastValid),
      ('profile', Vo2MaxOrigin.profile),
    ]) {
      final day = Vo2MaxDay.fromJson({'dayKey': '2026-12-24', 'source': wire});

      expect(day.source, origin, reason: wire);
    }
  });

  test('reads every withheld reason by its wire name', () {
    const wires = [
      'needs_birth_date',
      'age_out_of_range',
      'needs_sex',
      'needs_body',
      'confirm_body',
      'needs_activity',
      'confirm_activity',
      'not_applicable',
      'preparing',
      'not_enough_nights',
    ];

    expect([
      for (final wire in wires)
        Vo2MaxWithheld.fromJson({'reason': wire}).reason,
    ], Vo2MaxWithheldReason.values.where((reason) => reason != Vo2MaxWithheldReason.unknown));
  });

  test('a reason this app does not know reads as unknown', () {
    expect(
      Vo2MaxWithheld.fromJson({'reason': 'a_new_check'}).reason,
      Vo2MaxWithheldReason.unknown,
    );
  });

  test('an unknown dot weight parses to null', () {
    final day = Vo2MaxDay.fromJson({
      'dayKey': '2026-12-24',
      'totals30': [
        {'dayKey': '2026-12-24', 'value': 46, 'classification': 'bogus'},
      ],
    });

    expect(day.totals30.single.classification, isNull);
  });
}
