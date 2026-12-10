import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/health/sleep/sleep_summary.dart';

void main() {
  final session = SleepSession(
    startedAt: DateTime.utc(2026, 8, 1, 22),
    endedAt: DateTime.utc(2026, 8, 2, 6),
    score: 70,
    totalMins: 420,
    deepMins: 80,
    remMins: 90,
    lightMins: 250,
    wakeMins: 60,
    stagesTruncated: false,
  );
  final sleep = SleepDay(dayKey: '2026-08-02', main: session);

  test('daily sleep values take precedence with session fallbacks', () {
    final summary = resolveSleep(DayBundle(
      day: const DayMetric(
        dayKey: '2026-08-02',
        sleepScore: 85,
        sleepMins: 450,
        sleepDeepMins: 100,
        sleepWakeMins: 30,
        sleepEfficiencyPct: 94,
      ),
      sleep: sleep,
    ));
    expect(summary.score, 85);
    expect(summary.totalMins, 450);
    expect(summary.deepMins, 100);
    expect(summary.remMins, 90);
    expect(summary.lightMins, 250);
    expect(summary.wakeMins, 30);
    expect(summary.efficiencyPct, 94);
  });

  test('session-only sleep keeps its measured totals', () {
    final summary = resolveSleep(DayBundle(sleep: sleep));
    expect(summary.score, 70);
    expect(summary.totalMins, 420);
    expect(summary.wakeMins, 60);
  });

  test('absent sleep does not become a zero-minute measurement', () {
    final summary = resolveSleep(const DayBundle());
    expect(summary.score, isNull);
    expect(summary.totalMins, isNull);
  });
}
