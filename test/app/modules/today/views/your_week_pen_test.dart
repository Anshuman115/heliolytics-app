// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_moments.dart';
import 'package:heliolytics/app/modules/today/views/your_week_view.dart';

import '../../../core/support/screen_harness.dart';
import '../today_test_support.dart';

const String _weekStart = '2026-11-23';
const String _sunday = '2026-11-29';

/// The Sunday evening the frames draw: 19:40 on 29 November.
DateTime _eveningNow() => istAt(19, 40, day: 29);

class MockNudges extends Mock implements NudgesService {}

/// The Pen week: six recorded days, Saturday the busiest, five days at goal.
WeekSummary _storyWeek({bool rough = false, int recorded = 7}) {
  const steps = {
    '2026-11-23': 11240,
    '2026-11-24': 8900,
    '2026-11-25': 12300,
    '2026-11-26': 0,
    '2026-11-27': 10800,
    '2026-11-28': 13900,
    '2026-11-29': 10860,
  };
  const active = {
    '2026-11-23': 48,
    '2026-11-24': 31,
    '2026-11-25': 62,
    '2026-11-26': 0,
    '2026-11-27': 44,
    '2026-11-28': 75,
    '2026-11-29': 52,
  };
  final total = recorded == 7
      ? steps.values.reduce((a, b) => a + b)
      : steps.entries
            .where((entry) => entry.key.compareTo('2026-11-27') < 0)
            .fold(0, (sum, entry) => sum + entry.value);
  final last = rough ? (total / 0.72).round() : (total / 1.12).round();
  return WeekSummary(
    weekStart: _weekStart,
    days: [
      for (final entry in steps.entries)
        WeekSummaryDay(
          dayKey: entry.key,
          recorded:
              entry.key != '2026-11-26' &&
              (recorded == 7 || entry.key.compareTo('2026-11-27') < 0),
          steps: entry.value,
          goalMet: rough
              ? entry.key == '2026-11-28'
              : const {
                  '2026-11-23',
                  '2026-11-25',
                  '2026-11-27',
                  '2026-11-28',
                  '2026-11-29',
                }.contains(entry.key),
          activeMin: active[entry.key],
          workouts: entry.key == '2026-11-24' ? 0 : 1,
        ),
    ],
    lastWeek: WeekSummaryLastWeek(
      steps: last,
      activeMin: rough ? 480 : 380,
      workouts: rough ? 4 : 3,
    ),
    busiestDay: '2026-11-28',
  );
}

/// The week that last loaded, drawn under the failed card: 16–22 November.
WeekSummary _savedWeek() => WeekSummary(
  weekStart: '2026-11-16',
  days: [
    for (var index = 0; index < 7; index++)
      WeekSummaryDay(
        dayKey: shiftDayKey('2026-11-16', index),
        recorded: true,
        steps: 9780,
        goalMet: index < 4,
        activeMin: 40,
        workouts: 1,
      ),
  ],
  lastWeek: const WeekSummaryLastWeek(steps: 65000, workouts: 3),
);

/// The nights after each day, keyed by the morning they ended.
const Map<String, int> _nights = {
  '2026-11-24': 466,
  '2026-11-25': 422,
  '2026-11-26': 450,
  '2026-11-27': 418,
  '2026-11-28': 490,
  '2026-11-29': 490,
};

DayNotes _notes({String? storyNote, String eveningNote = 'good week'}) =>
    DayNotes(
      dayKey: _sunday,
      notes: {
        if (storyNote != null) 'today.your-week.week-story-page': storyNote,
        'today.moments.evening': eveningNote,
      },
    );

/// The week story and day by day pages over the fixture's services.
Widget _weekPage(
  TodayFixture fixture, {
  YourWeekPage page = YourWeekPage.weekStory,
  WeekSummary? saved,
  bool pending = false,
  bool failing = false,
  void Function(YourWeekController controller)? setup,
}) {
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  if (pending) {
    when(
      () => fixture.weekService.fetchWeek(any()),
    ).thenAnswer((_) => Completer<WeekSummary>().future);
  }
  if (failing) {
    when(() => fixture.weekService.fetchWeek(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/week-summary',
      ),
    );
  }
  final controller = YourWeekController(
    week: fixture.weekService,
    metrics: fixture.metrics,
    steps: fixture.stepsService,
    activities: fixture.activitiesService,
    notes: fixture.notesService,
    connectivity: fixture.connectivity,
    now: _eveningNow,
  );
  Get.put<YourWeekController>(controller, tag: YourWeekBinding.tag);
  addTearDown(
    () => Get.delete<YourWeekController>(tag: YourWeekBinding.tag, force: true),
  );
  controller.page.value = page;
  if (saved != null) controller.savedWeek.value = saved;
  setup?.call(controller);
  return const YourWeekView();
}

/// The evening Today page the first three frames draw, with the week card.
Widget _evening({
  required WeekSummary week,
  int steps = 10860,
  int energy = 40,
  double load = 12.4,
  String note = 'good week',
  List<ActivityMetric>? activities,
}) {
  final fixture =
      penMomentsFixture(
          now: _eveningNow(),
          steps: steps,
          energyNow: energy,
          drained: 30,
          load: load,
          hr: 69,
          readiness: 78,
          activities: activities ?? const [],
        )
        ..initialDayKey = _sunday
        ..week = week
        ..sleep = SleepDay(
          dayKey: _sunday,
          main: SleepSession(
            startedAt: istAt(22, 58, day: 29),
            endedAt: istAt(6, 44, day: 30),
            score: 81,
            totalMins: 440,
            deepMins: 88,
            remMins: 104,
            lightMins: 248,
            wakeMins: 2,
            stagesTruncated: false,
          ),
          naps: const [],
        )
        ..stepsDay = StepsDay(
          dayKey: _sunday,
          goal: 10000,
          hourly: const [
            0,
            0,
            0,
            0,
            0,
            0,
            120,
            300,
            180,
            0,
            160,
            240,
            520,
            240,
            0,
            0,
            90,
            210,
            180,
            0,
            0,
            0,
            0,
            0,
          ],
          asOfAt: _eveningNow(),
        )
        ..notes = _notes(eveningNote: note);
  const dayLoads = [2.1, 12.4, 9.2, 13.0, 6.0, 11.0, 4.0];
  final weekLoad = load;
  fixture.metric = ((key) {
    final offset = dayKeyToDate(
      _sunday,
    ).difference(dayKeyToDate(key)).inDays.abs();
    return dayMetric(
      key,
      readiness: 78,
      steps: steps,
      trainingLoad: offset == 0
          ? weekLoad
          : dayLoads[offset.clamp(0, dayLoads.length - 1)],
    );
  });
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  final nudges = MockNudges();
  when(
    () => nudges.fetchHealthDay(any()),
  ).thenAnswer((_) async => const Nudges());
  Get.put<StrapAlertController>(
    StrapAlertController(
      nudges: nudges,
      notes: fixture.notesService,
      now: _eveningNow,
    ),
  );
  addTearDown(() => Get.delete<StrapAlertController>(force: true));
  return const TodayMomentsView(forceMoment: TodayMoment.evening);
}

TodayFixture _storyFixture({
  bool rough = false,
  int recorded = 7,
  String? storyNote,
}) {
  final fixture = TodayFixture()
    ..now = _eveningNow()
    ..week = _storyWeek(rough: rough, recorded: recorded)
    ..notes = _notes(storyNote: storyNote);
  fixture.metric = ((key) {
    final nights = _nights[key];
    return dayMetric(key, sleepMins: nights);
  });
  return fixture;
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  screenCaptureTests('today/your-week', {
    '00-seven-days-up-on-last-week': () => _evening(week: _storyWeek()),
    '01-rough-week': () => _evening(
      week: _storyWeek(rough: true),
      steps: 3940,
      energy: 52,
      load: 2.1,
      note: 'go easy',
    ),
    '02-only-four-days-recorded': () => _evening(
      week: _storyWeek(recorded: 4),
      steps: 8120,
      note: 'welcome back',
    ),
    '03-week-story-page': () =>
        _weekPage(_storyFixture(storyNote: 'a strong week')),
    '04-day-by-day-page': () => _weekPage(
      _storyFixture(storyNote: 'a strong week'),
      page: YourWeekPage.dayByDay,
    ),
    '05-loading': () => _weekPage(_storyFixture(), pending: true),
    '06-failed-to-load': () =>
        _weekPage(_storyFixture(), failing: true, saved: _savedWeek()),
  });
}
