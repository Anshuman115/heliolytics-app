import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/habit_age_week.dart';

void main() {
  test('reads every withheld reason by its wire name', () {
    const wires = [
      'needs_birth_date',
      'age_out_of_range',
      'needs_sex',
      'not_applicable',
      'preparing',
      'building',
      'not_enough_resting_hr',
      'not_enough_steps',
      'not_enough_regularity',
      'not_enough_sleep',
    ];

    expect([
      for (final wire in wires)
        HabitAgeWithheld.fromJson({'reason': wire}).reason,
    ], HabitAgeWithheldReason.values.where((reason) => reason != HabitAgeWithheldReason.unknown));
  });

  test('a reason this app does not know reads as unknown', () {
    expect(
      HabitAgeWithheld.fromJson({'reason': 'a_new_check'}).reason,
      HabitAgeWithheldReason.unknown,
    );
  });
}
