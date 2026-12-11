import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/week_summary.dart';

void main() {
  test('WeekSummary round trips every field', () {
    const week = WeekSummary(
      weekStart: '2026-11-30',
      days: [
        WeekSummaryDay(
          dayKey: '2026-11-30',
          recorded: true,
          steps: 8120,
          goalMet: true,
          activeMin: 42,
          workouts: 1,
          asleepAfter: '23:05',
        ),
      ],
      lastWeek: WeekSummaryLastWeek(
        steps: 60120,
        activeMin: 280,
        workouts: 4,
      ),
      busiestDay: '2026-12-03',
    );

    expect(WeekSummary.fromJson(week.toJson()).toJson(), week.toJson());
  });

  test('WeekSummaryDay carries a day with no reading', () {
    const day = WeekSummaryDay(dayKey: '2026-12-02', recorded: false);

    final json = day.toJson();

    expect(json['steps'], isNull);
    expect(json['goalMet'], isNull);
    expect(json['activeMin'], isNull);
    expect(json['workouts'], isNull);
    expect(json['asleepAfter'], isNull);
    expect(WeekSummaryDay.fromJson(json).toJson(), json);
  });

  test('WeekSummary keeps an empty week without last week totals', () {
    const week = WeekSummary(weekStart: '2026-11-30');

    final json = week.toJson();

    expect(json['days'], isEmpty);
    expect(json.containsKey('lastWeek'), isFalse);
    expect(json['busiestDay'], isNull);
    expect(WeekSummary.fromJson(json).toJson(), json);
  });
}
