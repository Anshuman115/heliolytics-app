import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/models/workout_suggestion.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import '../../../support/sync_runs_mock.dart';
import '../../../support/test_server.dart';
import '../../../support/display_prefs.dart';

const _today = '2026-11-30';
const _past = '2026-11-28';

/// 10:00 IST on Monday 30 November 2026.
DateTime _now() => DateTime.utc(2026, 11, 30, 4, 30);

final UserProfile _completeProfile = UserProfile(
  birthDate: DateTime.utc(1990, 4, 12),
  sex: UserProfile.male,
);

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockActivities extends Mock implements ActivitiesService {
  _MockActivities() {
    when(() => changes).thenAnswer((_) => const Stream<String>.empty());
    when(
      () => fetchSuggestions(),
    ).thenAnswer((_) async => const <WorkoutSuggestion>[]);
  }
}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockProfileService extends Mock implements ProfileService {}

class _MockAuthStorage extends Mock implements AuthKeyStorage {}

class _MockNotes extends Mock implements NotesService {}

class _MockSleep extends Mock implements SleepService {}

class _Mocks {
  final _MockDailyMetrics metrics = _MockDailyMetrics();
  final _MockActivities activitiesService = _MockActivities();
  final _MockSeries series = _MockSeries();
  final _MockProfileService profileStorage = _MockProfileService();
  final RxBool phoneCopy = false.obs;
  final _MockAuthStorage authStorage = _MockAuthStorage();
  final _MockNotes notesService = _MockNotes();
  final _MockSleep sleepService = _MockSleep();
  final SyncRunsMock sync = SyncRunsMock();

  void stub({
    required String dayKey,
    required List<DayMetric> days,
    List<HeartRateSample> heartRate = const [],
    List<ActivityMetric> dayActivities = const [],
    List<WorkoutSuggestion> suggestions = const [],
    UserProfile? profile,
    bool noProfile = false,
    int? battery = 84,
    DayNotes? notes,
  }) {
    when(
      () => notesService.fetchDay(dayKey),
    ).thenAnswer((_) async => notes ?? DayNotes(dayKey: dayKey));
    when(
      () => metrics.fetchRange(from: shiftDayKey(dayKey, -30), to: dayKey),
    ).thenAnswer((_) async => days);
    when(
      () => series.fetchHeartRateForDay(dayKey),
    ).thenAnswer((_) async => heartRate);
    when(
      () => activitiesService.fetchDay(dayKey),
    ).thenAnswer((_) async => dayActivities);
    when(
      () => activitiesService.fetchSuggestions(),
    ).thenAnswer((_) async => suggestions);
    final resolved = noProfile ? null : (profile ?? _completeProfile);
    when(() => profileStorage.showingPhoneCopy).thenReturn(phoneCopy);
    when(
      () => profileStorage.fetchProfile(),
    ).thenAnswer((_) async => _details(resolved));
    when(() => authStorage.readBattery()).thenAnswer((_) async => battery);
  }

  void failMetrics(String dayKey) {
    when(
      () => metrics.fetchRange(from: shiftDayKey(dayKey, -30), to: dayKey),
    ).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
  }

  void failNotes(String dayKey) {
    when(() => notesService.fetchDay(dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: NotesService.path,
      ),
    );
  }

  DayController controller({required String dayKey, DateTime Function()? now}) {
    when(
      () => sleepService.changes,
    ).thenAnswer((_) => changes?.stream ?? const Stream<String>.empty());
    return DayController(
      dayKey: dayKey,
      metrics: metrics,
      activities: activitiesService,
      series: series,
      profile: profileStorage,
      auth: authStorage,
      notes: notesService,
      sleep: sleepService,
      sync: sync,
      trends: TrendsService(
        dailyMetrics: metrics,
        series: series,
        sleep: sleepService,
        activities: activitiesService,
      ),
      now: now,
    );
  }

  StreamController<String>? changes;
}

/// 31 days ending on [dayKey], with the selected day carrying the shown values.
List<DayMetric> _days(
  String dayKey, {
  double? selectedLoad = 12.4,
  double? previousLoad = 8.9,
  int? steps = 11240,
  int? kcal = 2480,
}) => [
  for (var i = 30; i >= 0; i--)
    DayMetric(
      dayKey: shiftDayKey(dayKey, -i),
      trainingLoad: i == 0 ? selectedLoad : previousLoad,
      steps: i == 0 ? steps : null,
      dayCaloriesKcal: i == 0 ? kcal : null,
    ),
];

/// [moderate] one-minute samples in zones 1-3 and [high] in zones 4-5.
List<HeartRateSample> _zoneHeartRate({int moderate = 84, int high = 18}) {
  final start = DateTime.utc(2026, 11, 30, 1, 40);
  return [
    for (var i = 0; i < moderate; i++)
      HeartRateSample(
        dayKey: _today,
        sampledAt: start.add(Duration(minutes: i)),
        bpm: 120,
      ),
    for (var i = 0; i < high; i++)
      HeartRateSample(
        dayKey: _today,
        sampledAt: start.add(Duration(minutes: moderate + i)),
        bpm: 160,
      ),
  ];
}

ActivityMetric _activity({
  String? id,
  required ActivityKind kind,
  required DateTime startedAt,
  required int durationSec,
  required String sportName,
  required int sportType,
}) => ActivityMetric(
  id: id,
  kind: kind,
  dayKey: _today,
  startedAt: startedAt,
  endedAt: startedAt.add(Duration(seconds: durationSec)),
  durationSec: durationSec,
  sportType: sportType,
  sportName: sportName,
  hasDetail: kind == ActivityKind.workout,
);

List<ActivityMetric> _todayActivities() => [
  _activity(
    kind: ActivityKind.workout,
    startedAt: DateTime.utc(2026, 11, 30, 1, 40),
    durationSec: 2538,
    sportName: 'Outdoor Running',
    sportType: 1,
  ),
  _activity(
    kind: ActivityKind.auto,
    startedAt: DateTime.utc(2026, 11, 30, 12, 35),
    durationSec: 2112,
    sportName: 'Walking',
    sportType: 3,
  ),
];

List<ActivityMetric> _pastActivities() => [
  _activity(
    kind: ActivityKind.workout,
    startedAt: DateTime.utc(2026, 11, 28, 3, 50),
    durationSec: 3100,
    sportName: 'Outdoor Running',
    sportType: 1,
  ),
  _activity(
    kind: ActivityKind.auto,
    startedAt: DateTime.utc(2026, 11, 28, 12, 10),
    durationSec: 1685,
    sportName: 'Walking',
    sportType: 3,
  ),
];

void main() {
  group('DayController states', () {
    test('a sleep change reloads only its own day', () async {
      final mocks = _Mocks()..changes = StreamController<String>.broadcast();
      addTearDown(mocks.changes!.close);
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now)..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(mocks.metrics);

      mocks.changes!.add(_past);
      await pumpEventQueue();
      verifyNever(
        () => mocks.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );

      mocks.changes!.add(_today);
      await pumpEventQueue();
      verify(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).called(1);
    });

    test('closing the day cancels its sleep subscription', () async {
      final mocks = _Mocks()..changes = StreamController<String>.broadcast();
      addTearDown(mocks.changes!.close);
      mocks.stub(dayKey: _today, days: _days(_today));
      final controller = mocks.controller(dayKey: _today, now: _now)..onInit();
      await pumpEventQueue();
      expect(mocks.changes!.hasListener, isTrue);

      controller.onClose();

      expect(mocks.changes!.hasListener, isFalse);
    });

    test('the phone profile copy shows the offline status', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      mocks.phoneCopy.value = true;
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.loaded);
      expect(controller.statusKind, DayStatusKind.offline);
    });

    test('a 12 h choice draws the workout times with am and pm', () async {
      addTearDown(Get.reset);
      await chooseDisplayPrefs(timeFormat: '12h');
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.activityRows.first.timeText, '7:10 am');
      expect(controller.activityRows.last.timeText, '6:05 pm');
    });

    test('loaded: today with every value', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.pageState, DayPageState.loaded);
      expect(controller.title, 'Mon 30 Nov');
      expect(controller.statusKind, DayStatusKind.battery);
      expect(controller.loadText, '12.4');
      expect(controller.baselineText, '8.9');
      expect(controller.loadChip, DayLoadChip.steady);
      expect(controller.stepsText, '11,240');
      expect(controller.kcalText, '2,480');
      expect(controller.zonesLowText, '1h 24m');
      expect(controller.zonesHighText, '18m');
      expect(controller.activities, hasLength(2));
      expect(controller.isToday, isTrue);
      expect(controller.comparisonBars, hasLength(30));
      expect(controller.comparisonBars.last, 12.4);
      expect(controller.weeklyBars, hasLength(7));
      expect(controller.weeklyBars.last, 12.4);
      expect(controller.weeklyDayInitials, ['T', 'W', 'T', 'F', 'S', 'S', 'M']);
      expect(controller.activityRows.first.title, 'Outdoor Running');
      expect(controller.activityRows.first.kind, ActivityKind.workout);
      expect(controller.activityRows.first.timeText, '7:10');
      expect(controller.activityRows.first.durationText, '42:18');
      expect(controller.activityRows.last.kind, ActivityKind.auto);
      expect(controller.activityRows.last.timeText, '18:05');
      expect(controller.activityRows.last.durationText, '35:12');
    });

    test('notes are fetched for the day and the row reads its slot', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
        notes: const DayNotes(
          dayKey: _today,
          notes: {'day-details.day': 'a steady push'},
        ),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      verify(() => mocks.notesService.fetchDay(_today)).called(1);
      expect(controller.dayNotes.value?.dayKey, _today);
      expect(controller.note, 'a steady push');
    });

    test(
      'a failed notes request leaves the note null and the day loads',
      () async {
        final mocks = _Mocks();
        mocks.stub(
          dayKey: _today,
          days: _days(_today),
          heartRate: _zoneHeartRate(),
          dayActivities: _todayActivities(),
        );
        mocks.failNotes(_today);
        final controller = mocks.controller(dayKey: _today, now: _now);

        await controller.load();

        expect(controller.dayNotes.value, isNull);
        expect(controller.note, isNull);
        expect(controller.status.value, LoadStatus.ready);
        expect(controller.pageState, DayPageState.loaded);
        expect(controller.activityRows, hasLength(2));
      },
    );

    test('past day: saved caption and past activities', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _past,
        days: _days(
          _past,
          selectedLoad: 16.2,
          previousLoad: 11.4,
          steps: 9480,
          kcal: 2310,
        ),
        heartRate: _zoneHeartRate(moderate: 66, high: 32),
        dayActivities: _pastActivities(),
      );
      final controller = mocks.controller(dayKey: _past, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.pastDay);
      expect(controller.title, 'Sat 28 Nov');
      expect(controller.statusKind, DayStatusKind.saved);
      expect(controller.isToday, isFalse);
      expect(controller.loadText, '16.2');
      expect(controller.baselineText, '11.4');
      expect(controller.zonesLowText, '1h 06m');
      expect(controller.zonesHighText, '32m');
      expect(controller.activityRows.first.durationText, '51:40');
      expect(controller.activityRows.last.durationText, '28:05');
    });

    test('load chip turns big above 1.5 times the 30-day average', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: 30, previousLoad: 20),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.loadChip, DayLoadChip.steady);

      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: 30.1, previousLoad: 20),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      await controller.load();

      expect(controller.loadChip, DayLoadChip.bigDay);
    });

    test('load chip needs both a load and an average', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: 12.4, previousLoad: null),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.loadText, '12.4');
      expect(controller.baselineText, isNull);
      expect(controller.loadChip, isNull);
    });

    test(
      'a suggestion attaches only to the exact auto row on its day',
      () async {
        const autoId = 'u1733015100';
        const keptId = 'u1733000001';
        final mocks = _Mocks();
        mocks.stub(
          dayKey: _today,
          days: _days(_today),
          dayActivities: [
            _activity(
              id: keptId,
              kind: ActivityKind.workout,
              startedAt: DateTime.utc(2026, 11, 30, 5, 10),
              durationSec: 1800,
              sportName: 'Walking',
              sportType: 3,
            ),
            _activity(
              id: autoId,
              kind: ActivityKind.auto,
              startedAt: DateTime.utc(2026, 11, 30, 12, 35),
              durationSec: 2112,
              sportName: 'Walking',
              sportType: 3,
            ),
          ],
          suggestions: [
            WorkoutSuggestion(
              id: autoId,
              start: DateTime.utc(2026, 11, 30, 12, 35),
              end: DateTime.utc(2026, 11, 30, 13, 10),
            ),
            WorkoutSuggestion(
              id: keptId,
              start: DateTime.utc(2026, 11, 30, 5, 10),
              end: DateTime.utc(2026, 11, 30, 5, 40),
            ),
            WorkoutSuggestion(
              id: autoId,
              start: DateTime.utc(2026, 11, 29, 7, 5),
              end: DateTime.utc(2026, 11, 29, 7, 40),
            ),
          ],
        );
        final controller = mocks.controller(dayKey: _today);
        await controller.load();

        final rows = controller.activityRows;
        expect(rows[0].suggestion, isNull);
        expect(rows[1].suggestion?.id, autoId);
        expect(controller.suggestionsById.keys, contains(autoId));
        expect(controller.suggestionsById.keys, contains(keptId));
      },
    );

    test(
      'an activity refresh keeps the period and updates both reads',
      () async {
        const autoId = 'u1733015100';
        final mocks = _Mocks();
        mocks.stub(
          dayKey: _today,
          days: _days(_today),
          dayActivities: [
            _activity(
              kind: ActivityKind.auto,
              startedAt: DateTime.utc(2026, 11, 30, 12, 35),
              durationSec: 2112,
              sportName: 'Walking',
              sportType: 3,
            ),
          ],
        );
        final controller = mocks.controller(dayKey: _today);
        await controller.load();
        expect(controller.period.value, TrendPeriod.week);
        final status = controller.status.value;

        when(() => mocks.activitiesService.fetchDay(_today)).thenAnswer(
          (_) async => [
            _activity(
              id: autoId,
              kind: ActivityKind.auto,
              startedAt: DateTime.utc(2026, 11, 30, 12, 35),
              durationSec: 2112,
              sportName: 'Walking',
              sportType: 3,
            ),
          ],
        );
        when(() => mocks.activitiesService.fetchSuggestions()).thenAnswer(
          (_) async => [
            WorkoutSuggestion(
              id: autoId,
              start: DateTime.utc(2026, 11, 30, 12, 35),
              end: DateTime.utc(2026, 11, 30, 13, 10),
            ),
          ],
        );

        await controller.refreshActivities();

        expect(controller.status.value, status);
        expect(controller.period.value, TrendPeriod.week);
        expect(controller.activityRows.single.suggestion?.id, autoId);
        expect(controller.history, isNotEmpty);
        verify(() => mocks.activitiesService.fetchDay(_today)).called(2);
        verify(() => mocks.activitiesService.fetchSuggestions()).called(2);
        verify(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -30),
            to: _today,
          ),
        ).called(2);
      },
    );

    test('an activity refresh rereads the day and its history', () async {
      final mocks = _Mocks();
      mocks.stub(dayKey: _today, days: _days(_today));
      final controller = mocks.controller(dayKey: _today);
      await controller.load();
      expect(controller.day.value?.trainingLoad, 12.4);

      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer(
        (_) async =>
            _days(_today, selectedLoad: 16.8, kcal: 2700, previousLoad: 10.0),
      );

      await controller.refreshActivities();

      expect(controller.day.value?.trainingLoad, 16.8);
      expect(controller.day.value?.dayCaloriesKcal, 2700);
      expect(controller.history.first.trainingLoad, 10.0);
      expect(controller.period.value, TrendPeriod.week);
      expect(controller.periodStatus.value, LoadStatus.ready);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('a failed history reread keeps the last day and history', () async {
      final mocks = _Mocks();
      mocks.stub(dayKey: _today, days: _days(_today));
      final controller = mocks.controller(dayKey: _today);
      await controller.load();
      final beforeHistory = controller.history.toList(growable: false);

      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );

      await controller.refreshActivities();

      expect(controller.day.value?.trainingLoad, 12.4);
      expect(controller.history.length, beforeHistory.length);
      expect(
        controller.history.first.trainingLoad,
        beforeHistory.first.trainingLoad,
      );
      expect(controller.status.value, LoadStatus.ready);
    });

    test('an activities read that fails before the history resolves is not '
        'an unhandled error', () async {
      final mocks = _Mocks();
      mocks.stub(dayKey: _today, days: _days(_today));
      final controller = mocks.controller(dayKey: _today);
      await controller.load();
      final beforeActivities = controller.activities.length;

      final history = Completer<List<DayMetric>>();
      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer((_) => history.future);
      when(() => mocks.activitiesService.fetchDay(_today)).thenAnswer(
        (_) => Future<List<ActivityMetric>>.error(
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/activities',
          ),
        ),
      );

      final unhandled = <Object>[];
      await runZonedGuarded(() async {
        final refresh = controller.refreshActivities();
        await Future<void>.delayed(Duration.zero);
        history.complete(_days(_today, selectedLoad: 16.8));
        await refresh;
        await Future<void>.delayed(Duration.zero);
      }, (error, _) => unhandled.add(error));

      expect(unhandled, isEmpty);
      expect(controller.day.value?.trainingLoad, 16.8);
      expect(controller.activities.length, beforeActivities);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('an activity refresh rereads the current M range', () async {
      final mocks = _Mocks();
      mocks.stub(dayKey: _today, days: _days(_today));
      final controller = mocks.controller(dayKey: _today);
      await controller.load();
      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -29),
          to: _today,
        ),
      ).thenAnswer(
        (_) async => [
          for (var i = 29; i >= 0; i--)
            DayMetric(
              dayKey: shiftDayKey(_today, -i),
              trainingLoad: i == 10 ? 3.5 : null,
            ),
        ],
      );
      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.periodBars[19], 3.5);

      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -29),
          to: _today,
        ),
      ).thenAnswer(
        (_) async => [
          for (var i = 29; i >= 0; i--)
            DayMetric(
              dayKey: shiftDayKey(_today, -i),
              trainingLoad: i == 10 ? 7.5 : null,
            ),
        ],
      );

      await controller.refreshActivities();

      expect(controller.period.value, TrendPeriod.month);
      expect(controller.periodStatus.value, LoadStatus.ready);
      expect(controller.periodBars[19], 7.5);
    });

    test('a stale load cannot replace a newer refresh', () async {
      const newId = 'u1733015100';
      const oldId = 'u1733000001';
      final changes = StreamController<String>();
      addTearDown(changes.close);
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        dayActivities: [
          _activity(
            id: oldId,
            kind: ActivityKind.auto,
            startedAt: DateTime.utc(2026, 11, 30, 12, 35),
            durationSec: 2112,
            sportName: 'Walking',
            sportType: 3,
          ),
        ],
        suggestions: [
          WorkoutSuggestion(
            id: oldId,
            start: DateTime.utc(2026, 11, 30, 12, 35),
            end: DateTime.utc(2026, 11, 30, 13, 10),
          ),
        ],
      );
      final loadDays = Completer<List<DayMetric>>();
      final loadActivities = Completer<List<ActivityMetric>>();
      final loadSuggestions = Completer<List<WorkoutSuggestion>>();
      when(
        () => mocks.activitiesService.changes,
      ).thenAnswer((_) => changes.stream);
      var dayCalls = 0;
      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer((_) {
        dayCalls++;
        if (dayCalls == 1) return loadDays.future;
        return Future<List<DayMetric>>.value(
          _days(_today, selectedLoad: 18.0, kcal: 2900, previousLoad: 11.0),
        );
      });
      var activityCalls = 0;
      when(() => mocks.activitiesService.fetchDay(_today)).thenAnswer((_) {
        activityCalls++;
        if (activityCalls == 1) return loadActivities.future;
        return Future<List<ActivityMetric>>.value([
          _activity(
            id: newId,
            kind: ActivityKind.auto,
            startedAt: DateTime.utc(2026, 11, 30, 12, 35),
            durationSec: 2112,
            sportName: 'Walking',
            sportType: 3,
          ),
        ]);
      });
      var suggestionCalls = 0;
      when(() => mocks.activitiesService.fetchSuggestions()).thenAnswer((_) {
        suggestionCalls++;
        if (suggestionCalls == 1) return loadSuggestions.future;
        return Future<List<WorkoutSuggestion>>.value([
          WorkoutSuggestion(
            id: newId,
            start: DateTime.utc(2026, 11, 30, 12, 35),
            end: DateTime.utc(2026, 11, 30, 13, 10),
          ),
        ]);
      });

      final controller = mocks.controller(dayKey: _today);
      controller.onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();

      changes.add(_today);
      await pumpEventQueue();

      expect(controller.day.value?.trainingLoad, 18.0);
      expect(controller.activities.single.id, newId);
      expect(controller.activityRows.single.suggestion?.id, newId);

      loadDays.complete(_days(_today, selectedLoad: 4.0, kcal: 1000));
      loadActivities.complete([
        _activity(
          id: oldId,
          kind: ActivityKind.auto,
          startedAt: DateTime.utc(2026, 11, 30, 12, 35),
          durationSec: 2112,
          sportName: 'Walking',
          sportType: 3,
        ),
      ]);
      loadSuggestions.complete([
        WorkoutSuggestion(
          id: oldId,
          start: DateTime.utc(2026, 11, 30, 12, 35),
          end: DateTime.utc(2026, 11, 30, 13, 10),
        ),
      ]);
      await pumpEventQueue();

      expect(controller.day.value?.trainingLoad, 18.0);
      expect(controller.activities.single.id, newId);
      expect(controller.activityRows.single.suggestion?.id, newId);
    });

    test('a failed suggestion refresh keeps the last Review row', () async {
      const autoId = 'u1733015100';
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        dayActivities: [
          _activity(
            id: autoId,
            kind: ActivityKind.auto,
            startedAt: DateTime.utc(2026, 11, 30, 12, 35),
            durationSec: 2112,
            sportName: 'Walking',
            sportType: 3,
          ),
        ],
        suggestions: [
          WorkoutSuggestion(
            id: autoId,
            start: DateTime.utc(2026, 11, 30, 12, 35),
            end: DateTime.utc(2026, 11, 30, 13, 10),
          ),
        ],
      );
      final controller = mocks.controller(dayKey: _today);
      await controller.load();
      expect(controller.activityRows.single.suggestion?.id, autoId);

      when(
        () => mocks.activitiesService.fetchSuggestions(),
      ).thenThrow(StateError('offline'));

      await controller.refreshActivities();

      expect(controller.activityRows.single.suggestion?.id, autoId);
    });

    test('no activities recorded', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.noActivities);
      expect(controller.activities, isEmpty);
      expect(controller.activityRows, isEmpty);
      expect(controller.zonesLowText, '1h 24m');
    });

    test('heart-rate detail missing', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.hrMissing);
      expect(controller.zonesLowText, '0:00');
      expect(controller.zonesHighText, '0:00');
      expect(controller.loadText, '12.4');
    });

    test('no trend when the week has no load', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: null, previousLoad: null),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.noTrend);
      expect(controller.hasTrend, isFalse);
      expect(controller.loadText, isNull);
      expect(controller.baselineText, isNull);
      expect(controller.loadChip, isNull);
      expect(controller.weeklyBars, everyElement(isNull));
    });

    test('no trend when only one day in the week has a load', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: 12.4, previousLoad: null),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.pageState, DayPageState.noTrend);
      expect(controller.hasTrend, isFalse);
      expect(controller.weeklyBars.where((load) => load != null), hasLength(1));
    });

    test('a trend when two days in the week have a load', () async {
      final mocks = _Mocks();
      final days = _days(_today, selectedLoad: 12.4, previousLoad: null);
      days[29] = DayMetric(dayKey: shiftDayKey(_today, -1), trainingLoad: 9.5);
      mocks.stub(
        dayKey: _today,
        days: days,
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.hasTrend, isTrue);
      expect(controller.pageState, DayPageState.loaded);
      expect(controller.weeklyBars.where((load) => load != null), hasLength(2));
    });

    group('load card period', () {
      Future<(_Mocks, DayController)> loaded() async {
        final mocks = _Mocks();
        mocks.stub(
          dayKey: _today,
          days: _days(_today),
          heartRate: _zoneHeartRate(),
          dayActivities: _todayActivities(),
        );
        final controller = mocks.controller(dayKey: _today, now: _now);
        await controller.load();
        return (mocks, controller);
      }

      test('W is the default and reads the days already loaded', () async {
        final (mocks, controller) = await loaded();

        expect(controller.period.value, TrendPeriod.week);
        expect(controller.periodBars, controller.weeklyBars);
        verifyNever(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -29),
            to: _today,
          ),
        );
      });

      test('M reads thirty daily loads ending on the day', () async {
        final (mocks, controller) = await loaded();
        when(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -29),
            to: _today,
          ),
        ).thenAnswer(
          (_) async => [
            for (var i = 29; i >= 0; i--)
              DayMetric(
                dayKey: shiftDayKey(_today, -i),
                trainingLoad: i == 0 ? 12.4 : (i == 10 ? 3.5 : null),
              ),
          ],
        );

        await controller.selectPeriod(TrendPeriod.month);

        expect(controller.period.value, TrendPeriod.month);
        expect(controller.periodStatus.value, LoadStatus.ready);
        expect(controller.periodBars, hasLength(30));
        expect(controller.periodBars[19], 3.5);
        expect(controller.periodBars.last, 12.4);
        expect(controller.periodHasTrend, isTrue);
        expect(controller.periodRange, (from: '1 Nov', to: '30 Nov'));
      });

      test('6M folds 180 days into twelve fifteen-day averages', () async {
        final (mocks, controller) = await loaded();
        when(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -179),
            to: _today,
          ),
        ).thenAnswer(
          (_) async => [
            for (var i = 179; i >= 0; i--)
              DayMetric(
                dayKey: shiftDayKey(_today, -i),
                trainingLoad: i < 15 ? 10.0 : 4.0,
              ),
          ],
        );

        await controller.selectPeriod(TrendPeriod.sixMonths);

        expect(controller.periodBars, hasLength(12));
        expect(controller.periodBars.first, 4.0);
        expect(controller.periodBars.last, 10.0);
        expect(controller.periodRange, (from: '4 Jun', to: '30 Nov'));
      });

      test('a range with one loaded day has no trend', () async {
        final (mocks, controller) = await loaded();
        when(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -29),
            to: _today,
          ),
        ).thenAnswer(
          (_) async => [const DayMetric(dayKey: _today, trainingLoad: 12.4)],
        );

        await controller.selectPeriod(TrendPeriod.month);

        expect(controller.periodStatus.value, LoadStatus.ready);
        expect(controller.periodHasTrend, isFalse);
      });

      test(
        'a failed range read fails and selecting it again retries',
        () async {
          final (mocks, controller) = await loaded();
          when(
            () => mocks.metrics.fetchRange(
              from: shiftDayKey(_today, -29),
              to: _today,
            ),
          ).thenThrow(
            const ApiException(
              type: ApiFailureType.serverError,
              path: '/api/daily-metrics',
            ),
          );

          await controller.selectPeriod(TrendPeriod.month);

          expect(controller.periodStatus.value, LoadStatus.failed);
          expect(controller.periodTrend.value, isNull);

          when(
            () => mocks.metrics.fetchRange(
              from: shiftDayKey(_today, -29),
              to: _today,
            ),
          ).thenAnswer(
            (_) async => [
              DayMetric(dayKey: shiftDayKey(_today, -1), trainingLoad: 9.5),
              const DayMetric(dayKey: _today, trainingLoad: 12.4),
            ],
          );
          await controller.selectPeriod(TrendPeriod.month);

          expect(controller.periodStatus.value, LoadStatus.ready);
          expect(controller.periodHasTrend, isTrue);
        },
      );

      test('a reply for a range the user left is dropped', () async {
        final (mocks, controller) = await loaded();
        final pending = Completer<List<DayMetric>>();
        when(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -179),
            to: _today,
          ),
        ).thenAnswer((_) => pending.future);

        final slow = controller.selectPeriod(TrendPeriod.sixMonths);
        expect(controller.periodStatus.value, LoadStatus.loading);
        await controller.selectPeriod(TrendPeriod.week);
        pending.complete([const DayMetric(dayKey: _today, trainingLoad: 12.4)]);
        await slow;

        expect(controller.period.value, TrendPeriod.week);
        expect(controller.periodTrend.value, isNull);
        expect(controller.periodStatus.value, LoadStatus.ready);
        expect(controller.periodBars, controller.weeklyBars);
      });

      test('reloading the day goes back to W', () async {
        final (mocks, controller) = await loaded();
        when(
          () => mocks.metrics.fetchRange(
            from: shiftDayKey(_today, -29),
            to: _today,
          ),
        ).thenAnswer((_) async => _days(_today).sublist(1));
        await controller.selectPeriod(TrendPeriod.month);

        await controller.load();

        expect(controller.period.value, TrendPeriod.week);
        expect(controller.periodTrend.value, isNull);
      });
    });

    test(
      'profile needed when the load is missing and the profile is empty',
      () async {
        final mocks = _Mocks();
        mocks.stub(
          dayKey: _today,
          days: _days(_today, selectedLoad: null, previousLoad: null),
          heartRate: _zoneHeartRate(),
          dayActivities: _todayActivities(),
          noProfile: true,
        );
        final controller = mocks.controller(dayKey: _today, now: _now);

        await controller.load();

        expect(controller.needsProfile, isTrue);
        expect(controller.pageState, DayPageState.needsProfile);
      },
    );

    test('profile needed when sex is missing', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today, selectedLoad: null, previousLoad: null),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
        profile: UserProfile(birthDate: DateTime.utc(1990, 4, 12)),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.needsProfile, isTrue);
      expect(controller.pageState, DayPageState.needsProfile);
    });

    test('a failed request is the error state', () async {
      final mocks = _Mocks();
      mocks.failMetrics(_today);
      final controller = mocks.controller(dayKey: _today, now: _now);

      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.pageState, DayPageState.error);
      expect(controller.statusKind, DayStatusKind.offline);
    });

    test('loading until the request answers', () async {
      final mocks = _Mocks();
      final range = Completer<List<DayMetric>>();
      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer((_) => range.future);
      when(
        () => mocks.series.fetchHeartRateForDay(_today),
      ).thenAnswer((_) async => const []);
      when(
        () => mocks.activitiesService.fetchDay(_today),
      ).thenAnswer((_) async => const []);
      when(
        () => mocks.profileStorage.showingPhoneCopy,
      ).thenReturn(mocks.phoneCopy);
      when(
        () => mocks.profileStorage.fetchProfile(),
      ).thenAnswer((_) async => _details(_completeProfile));
      when(() => mocks.authStorage.readBattery()).thenAnswer((_) async => 84);
      when(
        () => mocks.notesService.fetchDay(_today),
      ).thenAnswer((_) async => const DayNotes(dayKey: _today));
      final controller = mocks.controller(dayKey: _today, now: _now);

      controller.onInit();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.pageState, DayPageState.loading);
      expect(controller.statusKind, DayStatusKind.syncing);

      range.complete(const []);
      await Future<void>.delayed(Duration.zero);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('strain sheet opens and closes', () async {
      final mocks = _Mocks();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
        dayActivities: _todayActivities(),
      );
      final controller = mocks.controller(dayKey: _today, now: _now);
      await controller.load();

      expect(controller.strainSheetOpen.value, isFalse);
      controller.openStrainSheet();
      expect(controller.strainSheetOpen.value, isTrue);
      controller.closeStrainSheet();
      expect(controller.strainSheetOpen.value, isFalse);
    });
  });

  group('demo data', () {
    test('metrics-hr demo file parses through the real service', () async {
      final service = MetricSeriesService(testServer())
        ..demo = true
        ..fixtures = _demoBundle('metrics-hr');

      final samples = await service.fetchHeartRateForDay(todayDayKey());

      expect(samples, hasLength(288));
      expect(samples.first.bpm, 52);
    });

    test('activities demo file parses through the real service', () async {
      final service = ActivitiesService(testServer())
        ..demo = true
        ..fixtures = _demoBundle('activities');

      final activities = await service.fetchDay(todayDayKey());

      expect(activities, hasLength(2));
      expect(activities.first.title, 'Outdoor Running');
      expect(activities.last.title, 'Walking');
    });

    test('demo files show the loaded state', () async {
      final mocks = _Mocks();
      when(
        () => mocks.profileStorage.showingPhoneCopy,
      ).thenReturn(mocks.phoneCopy);
      when(
        () => mocks.profileStorage.fetchProfile(),
      ).thenAnswer((_) async => _details(_completeProfile));
      when(() => mocks.authStorage.readBattery()).thenAnswer((_) async => 84);
      when(
        () => mocks.notesService.fetchDay(todayDayKey()),
      ).thenAnswer((_) async => DayNotes(dayKey: todayDayKey()));
      final demoMetrics = DailyMetricsService(testServer())
        ..demo = true
        ..fixtures = _demoBundle('daily-metrics');
      final demoActivities = ActivitiesService(testServer())
        ..demo = true
        ..fixtures = _demoBundle('activities');
      final demoSeries = MetricSeriesService(testServer())
        ..demo = true
        ..fixtures = _demoBundle('metrics-hr');
      final controller = DayController(
        dayKey: todayDayKey(),
        metrics: demoMetrics,
        activities: demoActivities,
        series: demoSeries,
        profile: mocks.profileStorage,
        auth: mocks.authStorage,
        notes: mocks.notesService,
        sleep: mocks.sleepService,
        sync: mocks.sync,
        trends: TrendsService(
          dailyMetrics: demoMetrics,
          series: demoSeries,
          sleep: mocks.sleepService,
          activities: demoActivities,
        ),
      );

      await controller.load();

      expect(controller.pageState, DayPageState.loaded);
      expect(controller.loadText, '9.8');
      expect(controller.stepsText, '4,210');
      expect(controller.kcalText, '1,320');
      expect(controller.zonesLowText, '1h 24m');
      expect(controller.zonesHighText, '18m');
      expect(controller.statusKind, DayStatusKind.battery);
      expect(controller.activityRows, hasLength(2));
      expect(controller.activityRows.first.title, 'Outdoor Running');
      expect(controller.activityRows.first.kind, ActivityKind.workout);
      expect(controller.activityRows.first.timeText, '7:10');
      expect(controller.activityRows.first.durationText, '42:18');
    });
  });

  group('a sync run', () {
    Future<(_Mocks, DayController)> drawn() async {
      final mocks = _Mocks()
        ..stub(dayKey: _today, days: _days(_today, selectedLoad: null));
      final controller = mocks.controller(dayKey: _today, now: _now)..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      return (mocks, controller);
    }

    test('that uploads reads the day again without a loading state', () async {
      final (mocks, controller) = await drawn();
      mocks.stub(
        dayKey: _today,
        days: _days(_today),
        heartRate: _zoneHeartRate(),
      );
      final seen = <LoadStatus>[];
      final watching = ever<LoadStatus>(controller.status, seen.add);
      addTearDown(watching.dispose);

      mocks.sync.end(const SyncAccepted());
      await pumpEventQueue();

      expect(controller.loadText, '12.4');
      expect(controller.zonesLowText, '1h 24m');
      expect(seen, isEmpty);
    });

    test('that fails reads nothing', () async {
      final (mocks, controller) = await drawn();
      clearInteractions(mocks.metrics);

      mocks.sync.end(const SyncFailed('Stopped'));
      await pumpEventQueue();

      verifyNever(
        () => mocks.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );
      expect(controller.loadText, isNull);
    });

    test('an older load cannot replace the read after it', () async {
      final mocks = _Mocks()
        ..stub(dayKey: _today, days: _days(_today, selectedLoad: 3));
      final older = Completer<List<DayMetric>>();
      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer((_) => older.future);
      final controller = mocks.controller(dayKey: _today, now: _now)..onInit();
      addTearDown(controller.onClose);

      when(
        () => mocks.metrics.fetchRange(
          from: shiftDayKey(_today, -30),
          to: _today,
        ),
      ).thenAnswer((_) async => _days(_today));
      mocks.sync.end(const SyncAccepted());
      await pumpEventQueue();
      older.complete(_days(_today, selectedLoad: 3));
      await pumpEventQueue();

      expect(controller.loadText, '12.4');
    });
  });
}

FixtureStore _demoBundle(String name) => FixtureStore(
  bundle: _MemoryBundle({
    'assets/fixtures/demo/$name.json': File(
      'assets/fixtures/demo/$name.json',
    ).readAsStringSync(),
  }),
);

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(utf8.encode(value));
  }
}

UserProfileDetails _details(UserProfile? profile) => UserProfileDetails(
  name: profile?.name,
  birthDate: profile?.birthDate,
  sex: profile?.sex,
  heightCm: profile?.heightCm,
  weightKg: profile?.weightKg,
);
