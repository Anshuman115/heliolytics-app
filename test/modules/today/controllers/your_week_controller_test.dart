import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/modules/today/views/your_week_copy.dart';

import '../today_test_support.dart';
import '../../../support/display_prefs.dart';

const String weekStart = todayKey;

/// Sunday 6 December 2026: the last day of the week that starts on `weekStart`.
DateTime endOfWeek() => istAt(12, 0, month: 12, day: 6);

WeekSummaryDay weekDay(
  int index, {
  bool recorded = true,
  int steps = 10000,
  bool goalMet = true,
  int workouts = 0,
}) => WeekSummaryDay(
  dayKey: shiftDayKey(weekStart, index),
  recorded: recorded,
  steps: recorded ? steps : null,
  goalMet: recorded ? goalMet : null,
  workouts: recorded ? workouts : 0,
  asleepAfter: recorded ? '22:45' : null,
);

WeekSummary weekSummary({
  String start = weekStart,
  List<WeekSummaryDay>? days,
  int? lastWeekSteps = 50000,
  int? lastWeekStepDays,
  int? lastWeekWorkouts = 3,
  String? busiestDay,
}) => WeekSummary(
  weekStart: start,
  days: days ?? [for (var i = 0; i < 7; i++) weekDay(i)],
  lastWeek: WeekSummaryLastWeek(
    steps: lastWeekSteps,
    stepDays: lastWeekStepDays,
    workouts: lastWeekWorkouts,
  ),
  busiestDay: busiestDay,
);

/// [count] recorded days of [steps] each, the rest unrecorded.
List<WeekSummaryDay> recordedDays(int count, {int steps = 10000}) => [
  for (var i = 0; i < 7; i++) weekDay(i, recorded: i < count, steps: steps),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockWeek week;
  late MockMetrics metrics;
  late MockDailySteps steps;
  late MockActivities activities;
  late MockNotes notes;
  late ConnectivityState connectivity;

  setUp(() {
    week = MockWeek();
    metrics = MockMetrics();
    steps = MockDailySteps();
    activities = MockActivities();
    notes = MockNotes();
    connectivity = ConnectivityState();
    when(() => week.fetchWeek(any())).thenAnswer((_) async => weekSummary());
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => const <DayMetric>[]);
    when(
      () => steps.fetchDay(any()),
    ).thenAnswer((_) async => const StepsDay(dayKey: todayKey, goal: 10000));
    when(
      () => activities.fetchRange(any(), any()),
    ).thenAnswer((_) async => const <ActivityMetric>[]);
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => const DayNotes(
        dayKey: todayKey,
        notes: {'today.your-week.week-story-page': 'good week'},
      ),
    );
  });

  YourWeekController controller({String? dayKey, DateTime? now}) =>
      YourWeekController(
        week: week,
        metrics: metrics,
        steps: steps,
        activities: activities,
        notes: notes,
        connectivity: connectivity,
        dayKey: dayKey,
        now: () => now ?? fixedNow(),
      );

  void stubSleep(Map<String, int> sleep) {
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((invocation) async {
      final from = invocation.namedArguments[#from] as String;
      final to = invocation.namedArguments[#to] as String;
      final days = <DayMetric>[];
      var key = from;
      while (key.compareTo(to) <= 0) {
        days.add(DayMetric(dayKey: key, sleepMins: sleep[key]));
        key = shiftDayKey(key, 1);
      }
      return days;
    });
  }

  Future<YourWeekController> loaded({
    List<WeekSummaryDay>? days,
    int? lastWeekSteps = 50000,
    int? lastWeekWorkouts = 3,
    String? busiestDay,
    DateTime? now,
  }) async {
    when(() => week.fetchWeek(any())).thenAnswer(
      (_) async => weekSummary(
        days: days,
        lastWeekSteps: lastWeekSteps,
        lastWeekWorkouts: lastWeekWorkouts,
        busiestDay: busiestDay,
      ),
    );
    final data = controller(now: now);
    await data.load();
    return data;
  }

  test('an in-flight week draws loading', () async {
    final reply = Completer<WeekSummary>();
    when(() => week.fetchWeek(any())).thenAnswer((_) => reply.future);
    final data = controller();
    final pending = data.load();
    expect(data.state, YourWeekState.loading);
    reply.complete(weekSummary());
    await pending;
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('a failed read draws failed to load', () async {
    when(() => week.fetchWeek(any())).thenAnswer(
      (_) => Future<WeekSummary>.error(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/week-summary',
        ),
      ),
    );
    final data = controller();
    await data.load();
    expect(data.status.value, LoadStatus.failed);
    expect(data.state, YourWeekState.failedToLoad);
    expect(data.week.value, isNull);
    expect(data.savedWeek.value, isNull);
  });

  test('five recorded days at 1.10 times last week draw up', () async {
    final data = await loaded(days: recordedDays(5, steps: 11000));
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('five recorded days at 1.09 draw the up card', () async {
    final data = await loaded(days: recordedDays(5, steps: 10900));
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('five recorded days at 0.80 times last week draw rough', () async {
    final data = await loaded(
      days: recordedDays(5, steps: 8000),
      lastWeekSteps: 70000,
      now: endOfWeek(),
    );
    expect(data.state, YourWeekState.roughWeek);
  });

  test('five recorded days at 0.81 draw the up card', () async {
    final data = await loaded(
      days: recordedDays(5, steps: 8100),
      lastWeekSteps: 70000,
      now: endOfWeek(),
    );
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('four recorded days are too few before any comparison', () async {
    final data = await loaded(days: recordedDays(4, steps: 20000));
    expect(data.state, YourWeekState.onlyFourDaysRecorded);
  });

  test('a week with no recorded day is too few', () async {
    final data = await loaded(days: recordedDays(0));
    expect(data.state, YourWeekState.onlyFourDaysRecorded);
  });

  test('no last week total draws the card without a comparison', () async {
    final data = await loaded(
      days: [for (var i = 0; i < 7; i++) weekDay(i)],
      lastWeekSteps: null,
    );
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('the saved copy marks the offline state', () async {
    connectivity.markSavedCopy(istAt(9, 0));
    final data = await loaded();
    expect(data.offline, isTrue);
    expect(data.offlineSaved, isTrue);
    expect(data.savedCopyAt, istAt(9, 0));
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('the story and day by day pages select over the card', () async {
    final data = await loaded();
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
    data.openStory();
    expect(data.state, YourWeekState.weekStoryPage);
    data.openDayByDay();
    expect(data.state, YourWeekState.dayByDayPage);
    data.back();
    expect(data.state, YourWeekState.weekStoryPage);
    data.back();
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('a dot stands for 2,000 steps, rounded and capped at seven', () {
    expect(YourWeekController.dotsFor(null), 0);
    expect(YourWeekController.dotsFor(0), 0);
    expect(YourWeekController.dotsFor(999), 0);
    expect(YourWeekController.dotsFor(1000), 1);
    expect(YourWeekController.dotsFor(1999), 1);
    expect(YourWeekController.dotsFor(2000), 1);
    expect(YourWeekController.dotsFor(2999), 1);
    expect(YourWeekController.dotsFor(3000), 2);
    expect(YourWeekController.dotsFor(11240), 6);
    expect(YourWeekController.dotsFor(8900), 4);
    expect(YourWeekController.dotsFor(13900), 7);
    expect(YourWeekController.dotsFor(15000), 7);
    expect(YourWeekController.dotsFor(20000), 7);
  });

  test('the story dots line up with the days', () async {
    final data = await loaded(
      days: [
        weekDay(0, steps: 11240),
        weekDay(1, steps: 8900),
        weekDay(2, steps: 12300),
        weekDay(3, recorded: false),
        weekDay(4, steps: 10800),
        weekDay(5, steps: 13900),
        weekDay(6, steps: 10860),
      ],
    );
    expect(data.stepDots, [6, 4, 6, 0, 5, 7, 5]);
  });

  test('asleep is the night after each day', () async {
    stubSleep({for (var i = 1; i <= 7; i++) shiftDayKey(weekStart, i): i * 10});
    final data = await loaded();
    expect(data.asleepMins(shiftDayKey(weekStart, 0)), 10);
    expect(data.asleepMins(shiftDayKey(weekStart, 6)), 70);
    expect(data.avgAsleepMins, 40);
  });

  test('a night after an unrecorded day still counts', () async {
    stubSleep({shiftDayKey(weekStart, 4): 400});
    final data = await loaded(
      days: [
        weekDay(0, recorded: false),
        weekDay(1, recorded: false),
        weekDay(2, recorded: false),
        weekDay(3, recorded: false),
        weekDay(4),
        weekDay(5),
        weekDay(6),
      ],
    );
    expect(data.asleepMins(shiftDayKey(weekStart, 3)), 400);
    expect(data.avgAsleepMins, 400);
    expect(data.state, YourWeekState.onlyFourDaysRecorded);
  });

  test('totals and the averages the story page draws', () async {
    final data = await loaded(
      days: [
        weekDay(0, steps: 11240, workouts: 1, goalMet: true),
        weekDay(1, steps: 8900),
        weekDay(2, steps: 12300, workouts: 1),
        weekDay(3, recorded: false),
        weekDay(4, steps: 10800, workouts: 1),
        weekDay(5, steps: 13900),
        weekDay(6, steps: 10860, workouts: 1),
      ],
      busiestDay: shiftDayKey(weekStart, 5),
      now: endOfWeek(),
    );
    expect(data.recordedDays, 6);
    expect(data.weekSteps, 68000);
    expect(data.stepsPerDay, 11333);
    expect(data.workoutsTotal, 4);
    expect(data.lastWeekWorkouts, 3);
    expect(data.workoutsDelta, 1);
    expect(data.busiestDay, shiftDayKey(weekStart, 5));
  });

  test('a running week is compared by the day, not by the total', () async {
    // Monday to Thursday walked, Friday to Sunday not yet: 13,587 over four
    // days against last week's 22,270 over seven.
    final days = [
      weekDay(0, steps: 3400),
      weekDay(1, steps: 3300),
      weekDay(2, steps: 3500),
      weekDay(3, steps: 3387),
      for (var i = 4; i < 7; i++) weekDay(i, recorded: false),
    ];
    final data = await loaded(
      days: days,
      lastWeekSteps: 22270,
      now: istAt(12, 0, month: 12, day: 3),
    );
    expect(data.stepsChangePct, 7);
  });

  test('missing days in either week do not change the step comparison', () {
    int? change({required int recorded, int? lastSteps, int? lastDays}) =>
        YourWeekController.changePctOf(
          weekSummary(
            days: recordedDays(recorded, steps: 8000),
            lastWeekSteps: lastSteps,
            lastWeekStepDays: lastDays,
          ),
          asOf: shiftDayKey(weekStart, 6),
        );

    // 8,000 a day in both weeks, with days missing from one of them.
    expect(change(recorded: 7, lastSteps: 40000, lastDays: 5), 0);
    expect(change(recorded: 5, lastSteps: 56000, lastDays: 7), 0);
    // Four days or fewer last week are not compared.
    expect(change(recorded: 7, lastSteps: 32000, lastDays: 4), isNull);
    expect(change(recorded: 7, lastSteps: null, lastDays: 0), isNull);
    // A server without the count still means a whole week.
    expect(change(recorded: 7, lastSteps: 56000), 0);
  });

  test('a running week counts workouts against last week pace', () async {
    final days = [
      weekDay(0, workouts: 1),
      weekDay(1, workouts: 1),
      weekDay(2, workouts: 1),
      weekDay(3, workouts: 1),
      for (var i = 4; i < 7; i++) weekDay(i, recorded: false),
    ];
    // Last week's 7 workouts pace to 4 over four days, so this week is level.
    final level = await loaded(
      days: days,
      lastWeekWorkouts: 7,
      now: istAt(12, 0, month: 12, day: 3),
    );
    expect(level.workoutsDelta, 0);
    // Against 3 last week, the pace over four days is 1.7: four workouts are
    // two ahead, not the whole-week gap of one.
    final ahead = await loaded(
      days: days,
      lastWeekWorkouts: 3,
      now: istAt(12, 0, month: 12, day: 3),
    );
    expect(ahead.workoutsDelta, 2);
  });

  test('the row change is the signed percent against last week', () async {
    final data = await loaded(
      days: recordedDays(7, steps: 8000),
      lastWeekSteps: 50000,
      now: endOfWeek(),
    );
    expect(data.stepsChangePct, 12);
    expect(data.state, YourWeekState.sevenDaysUpOnLastWeek);
  });

  test('the note comes from the server and a failure leaves it null', () async {
    final data = await loaded();
    expect(data.storyNote, 'good week');
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) => Future<DayNotes>.error(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        ),
      ),
    );
    final second = controller();
    await second.load();
    expect(second.storyNote, isNull);
  });

  test('a failed refresh keeps the week that loaded', () async {
    when(() => week.fetchWeek(any())).thenAnswer((invocation) {
      final start = invocation.positionalArguments.first as String;
      if (start == weekStart) return Future.value(weekSummary());
      return Future<WeekSummary>.error(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/week-summary',
        ),
      );
    });
    final data = controller();
    await data.load();
    expect(data.week.value, isNotNull);
    await data.selectDay(shiftDayKey(weekStart, 7));
    expect(data.status.value, LoadStatus.failed);
    expect(data.state, YourWeekState.failedToLoad);
    expect(data.week.value, isNull);
    expect(data.savedWeek.value?.weekStart, weekStart);
    expect(data.savedWeekStepsPerDay, 10000);
  });

  test(
    'a week selected while a read is in flight keeps the new week',
    () async {
      final slow = Completer<WeekSummary>();
      when(() => week.fetchWeek(any())).thenAnswer((invocation) {
        final start = invocation.positionalArguments.first as String;
        if (start == weekStart) return slow.future;
        return Future.value(weekSummary(start: start, days: recordedDays(2)));
      });
      final data = controller();
      final first = data.load();
      await data.selectDay(shiftDayKey(weekStart, 7));
      slow.complete(weekSummary());
      await first;
      expect(data.weekStart, shiftDayKey(weekStart, 7));
      expect(data.recordedDays, 2);
      expect(data.state, YourWeekState.onlyFourDaysRecorded);
    },
  );

  test('weekStartFor finds the Monday of any day', () {
    for (var i = 0; i < 7; i++) {
      expect(
        YourWeekController.weekStartFor(shiftDayKey(weekStart, i)),
        weekStart,
      );
    }
    expect(
      YourWeekController.weekStartFor(shiftDayKey(weekStart, 7)),
      shiftDayKey(weekStart, 7),
    );
  });

  test('the week request sends the chosen week start', () async {
    addTearDown(Get.reset);
    final sunday = shiftDayKey(weekStart, 6);
    for (final (preference, daysBack) in [
      ('monday', 6),
      ('sunday', 0),
      ('saturday', 1),
    ]) {
      final start = shiftDayKey(sunday, -daysBack);
      await chooseDisplayPrefs(weekStart: preference);
      clearInteractions(week);
      final data = controller(dayKey: sunday);
      await data.load();

      expect(data.weekStart, start);
      expect(data.weekEnd, shiftDayKey(start, 6));
      verify(() => week.fetchWeek(start)).called(1);
    }
  });

  test('the day letters start on the chosen day', () async {
    addTearDown(Get.reset);
    await chooseDisplayPrefs(weekStart: 'sunday');
    expect(YourWeekCopy.dayLetters.join(), 'SMTWTFS');
    await chooseDisplayPrefs(weekStart: 'monday');
    expect(YourWeekCopy.dayLetters.join(), 'MTWTFSS');
  });

  test('today draws Tonight until its night ends', () async {
    final data = await loaded();
    expect(data.isTonight(todayKey), isTrue);
    expect(data.isTonight(yesterdayKey), isFalse);
    stubSleep({shiftDayKey(todayKey, 1): 450});
    final withNight = await loaded();
    expect(withNight.asleepMins(todayKey), 450);
    expect(withNight.isTonight(todayKey), isFalse);
  });

  test('the story note reads its own slot', () async {
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => const DayNotes(
        dayKey: todayKey,
        notes: {'today.your-week.week-story-page': 'a strong week'},
      ),
    );
    final data = await loaded();
    expect(data.storyNote, 'a strong week');
  });

  test('a day sport comes from that day activity', () async {
    final wednesday = shiftDayKey(todayKey, 2);
    when(() => activities.fetchRange(any(), any())).thenAnswer(
      (_) async => [
        ActivityMetric(
          kind: ActivityKind.workout,
          dayKey: wednesday,
          startedAt: fixedNow(),
          endedAt: fixedNow(),
          durationSec: 2700,
          sportType: 2,
          sportName: 'Running',
          hasDetail: false,
        ),
      ],
    );
    final data = await loaded();
    expect(data.sportFor(wednesday), 'Running');
    expect(data.sportFor(todayKey), isNull);
  });

  test('the goal comes from the shown day steps', () async {
    when(
      () => steps.fetchDay(any()),
    ).thenAnswer((_) async => const StepsDay(dayKey: todayKey, goal: 7500));
    final data = await loaded();
    expect(data.stepGoal.value, 7500);
  });

  group('share', () {
    YourWeekController withShare(
      Future<ShareResult> Function(ShareParams) share,
    ) => YourWeekController(
      week: week,
      metrics: metrics,
      steps: steps,
      activities: activities,
      notes: notes,
      connectivity: connectivity,
      now: fixedNow,
      share: share,
    );

    test('shares only the text it is given, with the page title', () async {
      final sent = <ShareParams>[];
      final data = withShare((params) async {
        sent.add(params);
        return const ShareResult('', ShareResultStatus.success);
      });
      await data.load();

      expect(data.canShare, isTrue);
      expect(await data.shareWeek('the week', subject: 'Your week'), isTrue);
      expect(sent.single.text, 'the week');
      expect(sent.single.subject, 'Your week');
      expect(sent.single.files, isNull);
      expect(data.shareFailed.value, isFalse);
    });

    test('a dismissed sheet is not a failure', () async {
      final data = withShare(
        (_) async => const ShareResult('', ShareResultStatus.dismissed),
      );
      await data.load();

      expect(await data.shareWeek('the week'), isFalse);
      expect(data.shareFailed.value, isFalse);
    });

    test('a sheet that cannot open sets the failure and the next share '
        'clears it', () async {
      var fail = true;
      final data = withShare((_) async {
        if (fail) throw StateError('no sheet');
        return const ShareResult('', ShareResultStatus.success);
      });
      await data.load();

      expect(await data.shareWeek('the week'), isFalse);
      expect(data.shareFailed.value, isTrue);

      fail = false;
      expect(await data.shareWeek('the week'), isTrue);
      expect(data.shareFailed.value, isFalse);
    });

    test('nothing is shared while loading, after a failed load, with no '
        'recorded day or on the day by day page', () async {
      var calls = 0;
      Future<ShareResult> share(ShareParams _) async {
        calls++;
        return const ShareResult('', ShareResultStatus.success);
      }

      final pending = Completer<WeekSummary>();
      when(() => week.fetchWeek(any())).thenAnswer((_) => pending.future);
      final loading = withShare(share);
      final load = loading.load();
      expect(loading.canShare, isFalse);
      expect(await loading.shareWeek('x'), isFalse);
      pending.complete(weekSummary());
      await load;
      expect(loading.canShare, isTrue);

      loading.openDayByDay();
      expect(loading.canShare, isFalse);
      expect(await loading.shareWeek('x'), isFalse);

      when(() => week.fetchWeek(any())).thenThrow(
        const ApiException(type: ApiFailureType.serverError, path: '/api/week'),
      );
      final failed = withShare(share);
      await failed.load();
      expect(failed.canShare, isFalse);
      expect(await failed.shareWeek('x'), isFalse);

      when(
        () => week.fetchWeek(any()),
      ).thenAnswer((_) async => weekSummary(days: recordedDays(0)));
      final empty = withShare(share);
      await empty.load();
      expect(empty.canShare, isFalse);
      expect(await empty.shareWeek('x'), isFalse);

      expect(calls, 0);
    });
  });

  test('a past week reports it is not this week', () async {
    final shown = await loaded();
    expect(shown.isThisWeek, isTrue);
    final past = YourWeekController(
      week: week,
      metrics: metrics,
      steps: steps,
      activities: activities,
      notes: notes,
      connectivity: connectivity,
      now: fixedNow,
      dayKey: shiftDayKey(todayKey, -7),
    );
    await past.load();
    expect(past.isThisWeek, isFalse);
  });
}
