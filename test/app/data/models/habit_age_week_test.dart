import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/habit_age_week.dart';

void main() {
  test('HabitAgeWeek round trips an estimate and its habits', () {
    const week = HabitAgeWeek(
      weekStart: '2026-11-30',
      age: 34.2,
      low: 32.8,
      high: 35.9,
      pace: 0.6,
      habits: [
        HabitAgeHabit(
          key: 'strength',
          label: 'Strength',
          reason: 'None recorded',
        ),
        HabitAgeHabit(
          key: 'sleep',
          label: 'Time asleep',
          effectYears: 0,
          input: '7h 46m a night',
        ),
      ],
      nextUpdate: '2026-12-07',
      wornDays: HabitAgeCoverage(n: 30, of: 30),
      fullDays: HabitAgeCoverage(n: 20, of: 20),
      sleepNights: HabitAgeCoverage(n: 7, of: 7),
    );

    final json = week.toJson();

    expect(json['withheld'], isNull);
    expect(HabitAgeWeek.fromJson(json).toJson(), json);
  });

  test('HabitAgeWeek keeps the coverage of a withheld week', () {
    const week = HabitAgeWeek(
      weekStart: '2026-11-30',
      habits: [HabitAgeHabit(key: 'resting_hr', label: 'Resting HR')],
      withheld: 'building',
      nextUpdate: '2026-12-07',
      wornDays: HabitAgeCoverage(n: 18, of: 30),
    );

    final json = week.toJson();

    expect(week.hasEstimate, isFalse);
    expect(json.containsKey('age'), isFalse);
    expect(json['withheld'], 'building');
    expect(HabitAgeWeek.fromJson(json).toJson(), json);
  });

  test('HabitAgeWeek reads a week with no estimate fields', () {
    final week = HabitAgeWeek.fromJson({'weekStart': '2026-11-30'});

    expect(week.age, isNull);
    expect(week.low, isNull);
    expect(week.high, isNull);
    expect(week.pace, isNull);
    expect(week.habits, isEmpty);
    expect(week.wornDays, isNull);
    expect(week.toJson(), {
      'weekStart': '2026-11-30',
      'habits': [],
      'withheld': null,
    });
  });

  test('HabitAgeCoverage is complete only at its minimum', () {
    expect(const HabitAgeCoverage(n: 18, of: 30).isComplete, isFalse);
    expect(const HabitAgeCoverage(n: 30, of: 30).isComplete, isTrue);
    expect(const HabitAgeCoverage(n: 0, of: 0).isComplete, isFalse);
  });
}
