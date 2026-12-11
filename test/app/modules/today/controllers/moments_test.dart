import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';

import '../today_test_support.dart';

Future<TodayController> _load(TodayFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });

  group('moment clock windows', () {
    test('waking runs to noon, then midday takes over', () async {
      final before = TodayFixture()..now = istAt(11, 59);
      expect((await _load(before)).moment, TodayMoment.waking);

      final noon = TodayFixture()..now = istAt(12, 0);
      expect((await _load(noon)).moment, TodayMoment.midday);
    });

    test('midday runs to 17:00, then the evening takes over', () async {
      final before = TodayFixture()..now = istAt(16, 59);
      expect((await _load(before)).moment, TodayMoment.midday);

      final five = TodayFixture()..now = istAt(17, 0);
      expect((await _load(five)).moment, TodayMoment.evening);
    });

    test('night starts at 21:00 when the plan is 0 to 60 away', () async {
      final early = TodayFixture()..now = istAt(20, 59);
      expect((await _load(early)).moment, TodayMoment.evening);

      final atNine = TodayFixture()
        ..now = istAt(21, 0)
        ..plan = const SleepPlan(bedtime: '22:55', wakeWeekday: '06:30');
      // 115 minutes away, so the evening still applies.
      expect((await _load(atNine)).moment, TodayMoment.evening);

      final within = TodayFixture()
        ..now = istAt(21, 55)
        ..plan = const SleepPlan(bedtime: '22:55', wakeWeekday: '06:30');
      expect((await _load(within)).moment, TodayMoment.night);

      final atBedtime = TodayFixture()
        ..now = istAt(22, 55)
        ..plan = const SleepPlan(bedtime: '22:55', wakeWeekday: '06:30');
      expect((await _load(atBedtime)).moment, TodayMoment.night);
    });

    test('past midnight is night until 05:00', () async {
      final night = TodayFixture()..now = istAt(0, 30);
      expect((await _load(night)).moment, TodayMoment.night);

      final lastMinute = TodayFixture()..now = istAt(4, 59);
      expect((await _load(lastMinute)).moment, TodayMoment.night);

      final dawn = TodayFixture()..now = istAt(5, 0);
      expect((await _load(dawn)).moment, TodayMoment.waking);
    });
  });

  group('workout window', () {
    TodayFixture fixtureAt(int hour, int minute) => TodayFixture()
      ..now = istAt(hour, minute)
      ..recovery = const RecoveryTime(dayKey: todayKey, recovered: true);

    test('opens 30 minutes before the usual 17:45 run', () async {
      expect(
        (await _load(fixtureAt(17, 14))).moment,
        TodayMoment.evening,
      );
      expect((await _load(fixtureAt(17, 15))).moment, TodayMoment.workout);
      expect((await _load(fixtureAt(17, 45))).moment, TodayMoment.workout);
      expect((await _load(fixtureAt(18, 14))).moment, TodayMoment.workout);
      expect(
        (await _load(fixtureAt(18, 15))).moment,
        TodayMoment.workout,
      );
      expect(
        (await _load(fixtureAt(18, 16))).moment,
        TodayMoment.evening,
      );
    });

    test('needs a Push or Train verdict', () async {
      final fixture = fixtureAt(17, 45)
        ..metric = (dayKey) => dayMetric(dayKey, verdict: Verdict.easy);
      expect((await _load(fixture)).moment, TodayMoment.evening);
    });

    test('needs the last workout recovered', () async {
      final fixture = TodayFixture()..now = istAt(17, 45);
      expect((await _load(fixture)).moment, TodayMoment.evening);
    });

    test('uses the sport recorded most often as the usual start', () async {
      final controller = await _load(fixtureAt(17, 45));
      final usual = controller.usualWorkout;
      expect(usual, isNotNull);
      expect(usual!.name, 'Running');
      expect(usual.startMin, 17 * 60 + 45);
      expect(usual.startClock, '17:45');
      expect(usual.lastAt, istAt(17, 45));
    });
  });

  group('after a workout', () {
    TodayFixture fixtureWithHr(int bpm) => TodayFixture()
      ..now = istAt(10, 0)
      ..liveBpm = bpm;

    test('needs resting plus 20 bpm', () async {
      expect((await _load(fixtureWithHr(73))).moment, TodayMoment.waking);
      expect((await _load(fixtureWithHr(74))).moment, TodayMoment.after);
    });

    test('stops at the workout end heart rate', () async {
      expect((await _load(fixtureWithHr(127))).moment, TodayMoment.after);
      expect((await _load(fixtureWithHr(128))).moment, TodayMoment.waking);
    });

    test('a live workout overrides the after window', () async {
      final now = DateTime.utc(2026, 11, 30, 3, 30);
      final fixture = fixtureWithHr(90)
        ..now = now
        ..liveRecording = WorkoutRecording(
          session: WorkoutSession(
            sportId: 'run',
            state: WorkoutSessionState.recording,
            startedAt: now.subtract(const Duration(minutes: 21)),
            elapsedSec: 1260,
          ),
          gpsAccuracyM: 8,
          findingGps: false,
          autoPauseAfter: const Duration(minutes: 5),
          stillSince: now,
          estimateDistanceM: 0,
          estimatePaceSecPerKm: 0,
          avgPaceSecPerKm: 0,
          avgBpm: null,
          kcal: 0,
        );
      final controller = await _load(fixture);
      expect(controller.moment, TodayMoment.during);
    });

    test('reads the latest recorded heart rate when the strap is idle',
        () async {
      final fixture = TodayFixture()
        ..now = istAt(10, 0)
        ..heartRate = const MetricDaySummary(dayKey: todayKey, value: 74);
      final controller = await _load(fixture);
      expect(controller.currentHr, 74);
      expect(controller.moment, TodayMoment.after);
    });
  });

  test('a failed moment read leaves the page loaded', () async {
    final fixture = TodayFixture()
      ..momentsFail = true
      ..now = istAt(10, 0);
    final controller = await _load(fixture);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.energyDay.value, isNull);
    expect(controller.stepsDay.value, isNull);
    expect(controller.recoveryTime.value, isNull);
    expect(controller.weekSummary.value, isNull);
    expect(controller.regularity.value, isNull);
    expect(controller.recentActivities, isEmpty);
    expect(controller.moment, TodayMoment.waking);
  });

  test('no recorded sport leaves the workout moment unreachable', () async {
    final fixture = TodayFixture()
      ..now = istAt(17, 45)
      ..recent = []
      ..recovery = const RecoveryTime(dayKey: todayKey, recovered: true);
    final controller = await _load(fixture);
    expect(controller.usualWorkout, isNull);
    expect(controller.moment, TodayMoment.evening);
  });
}
