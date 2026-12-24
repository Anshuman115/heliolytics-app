import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';

import '../live_glance/live_glance_test_support.dart';
import '../../support/memory_settings.dart';
import '../../support/test_server.dart';

const String todayKey = '2026-11-30';
const String yesterdayKey = '2026-11-29';
const String savedKey = '2026-11-28';

/// 10:00 on Monday 30 November 2026, IST.
DateTime fixedNow() => DateTime.utc(2026, 11, 30, 4, 30);

/// The UTC instant for [hour]:[minute] IST on [day] of [month] 2026.
DateTime istAt(
  int hour,
  int minute, {
  int second = 0,
  int month = 11,
  int day = 30,
}) => DateTime.utc(
  2026,
  month,
  day,
  hour,
  minute,
  second,
).subtract(const Duration(hours: 5, minutes: 30));

DateTime _ist(int day, int hour, int minute) => DateTime.utc(
  2026,
  11,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

/// The band the 30 dots show for a day: derived from the day number so a test
/// can name the expected value.
ReadinessBand bandFor(String dayKey) =>
    ReadinessBand.values[dayKeyToDate(dayKey).day % 3];

DayMetric defaultDayMetric(String dayKey) => dayMetric(dayKey);

DayMetric dayMetric(
  String dayKey, {
  int? readiness = 84,
  ReadinessBand? band,
  Verdict? verdict = Verdict.push,
  ReadinessStatus status = ReadinessStatus.scored,
  int baselineNights = 30,
  List<ReadinessContributor>? contributors,
  double? hrv = 52,
  double? restingHr = 54,
  double? temp = 0.1,
  double? breath = 14.2,
  double? spo2 = 97,
  int spo2Samples = 120,
  double? trainingLoad = 12.4,
  int steps = 11240,
  int? dayCaloriesKcal = 2480,
  int? workoutCalories = 900,
  double? stressAvg = 32,
  int? sleepDebtMin,
  int? sleepEfficiencyPct,
  int? sleepMins,
}) {
  return DayMetric(
    dayKey: dayKey,
    steps: steps,
    avgHr: 62,
    restingHr: restingHr,
    hrvRmssd: hrv,
    respRate: breath,
    spo2Avg: spo2,
    spo2Samples: spo2Samples,
    stressAvg: stressAvg,
    skinTempDeviationC: temp,
    sleepScore: 86,
    sleepMins: sleepMins ?? 466,
    sleepDebtMin: sleepDebtMin,
    sleepEfficiencyPct: sleepEfficiencyPct,
    workoutCount: 1,
    autoActivityCount: 1,
    workoutCalories: workoutCalories,
    dayCaloriesKcal: dayCaloriesKcal,
    trainingLoad: trainingLoad,
    readiness: readiness,
    readinessBand: band ?? bandFor(dayKey),
    readinessComponents: ReadinessComponents(
      status: status,
      baselineNights: baselineNights,
      contributors:
          contributors ??
          [
            ReadinessContributor(name: 'hrv', value: hrv, delta: 2),
            const ReadinessContributor(name: 'sleeping_hr', value: 54),
            const ReadinessContributor(name: 'resp_rate', value: 14.2),
            const ReadinessContributor(name: 'sleep', value: 86),
          ],
    ),
    verdict: verdict,
  );
}

SleepDay defaultSleep() => SleepDay(
  dayKey: todayKey,
  main: SleepSession(
    startedAt: _ist(29, 22, 58),
    endedAt: _ist(30, 6, 44),
    score: 86,
    totalMins: 466,
    deepMins: 90,
    remMins: 110,
    lightMins: 264,
    wakeMins: 2,
    stagesTruncated: false,
  ),
  naps: const [],
);

List<ActivityMetric> defaultActivities() => [
  ActivityMetric(
    id: 'w1796000001',
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: _ist(30, 18, 5),
    endedAt: _ist(30, 18, 40),
    durationSec: 2100,
    sportType: 1,
    sportName: 'Walking',
    hasDetail: true,
    distanceM: 1200,
    maxHr: 128,
  ),
  ActivityMetric(
    id: 'w1796000002',
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: _ist(30, 7, 10),
    endedAt: _ist(30, 7, 52),
    durationSec: 2520,
    sportType: 2,
    sportName: 'Running',
    hasDetail: true,
    distanceM: 6100,
    maxHr: 162,
  ),
];

/// The plan OpenPencil's Evening frames count down to: lights out 22:45 with a
/// 35 minute wind down from 22:10.
SleepPlan defaultSleepPlan() => const SleepPlan(
  sleepNeedMin: 480,
  wakeWeekday: '06:30',
  wakeWeekend: '07:30',
  daysMask: '1111111',
  windDownLeadMin: 35,
  bedtime: '22:45',
);

StepsDay defaultSteps() =>
    const StepsDay(dayKey: todayKey, goal: 8000, usualByNow: 6100);

WeekSummary defaultWeek() => const WeekSummary(
  weekStart: '2026-11-30',
  days: [
    WeekSummaryDay(
      dayKey: todayKey,
      recorded: true,
      steps: 9210,
      goalMet: true,
      workouts: 1,
      asleepAfter: '22:45',
    ),
  ],
  lastWeek: WeekSummaryLastWeek(steps: 61200, workouts: 5),
);

YourNormal defaultNormal() => const YourNormal(
  dayKey: todayKey,
  baseline: YourNormalBaseline(nights: 30, of: 30),
  signals: [
    YourNormalSignal(id: 'hrv', today: 52, low: 44, high: 68),
    YourNormalSignal(id: 'rhr', today: 54, low: 49, high: 58),
    YourNormalSignal(id: 'breath', today: 14.2, low: 13.4, high: 15.2),
    YourNormalSignal(id: 'temp', today: 0.1, low: -0.3, high: 0.4),
  ],
);

DayNotes defaultNotes() => const DayNotes(
  dayKey: todayKey,
  notes: {TodayController.noteSlot: 'you today'},
);

/// A calm served day of hourly stress for tests that do not read the strip.
StressDaySummary defaultStress() => _openPencilStress(const [
  7,
  8,
  6,
  9,
  12,
  15,
  11,
  9,
  13,
  18,
  14,
  10,
  8,
  7,
], average: 32);

class MockMetrics extends Mock implements DailyMetricsService {}

class MockSleep extends Mock implements SleepService {}

class MockActivities extends Mock implements ActivitiesService {}

class MockNormal extends Mock implements YourNormalService {}

class MockNotes extends Mock implements NotesService {}

class MockTrends extends Mock implements TrendsService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockBand extends Mock implements BandSessionService {}

class MockWear extends Mock implements WearSegmentsService {}

class MockCheckIns extends Mock implements CheckInsService {}

class MockProfile extends Mock implements ProfileService {}

class MockSync extends Mock implements SyncOrchestratorService {}

class MockCache extends Mock implements DailyBundleCacheStorage {}

class MockWindDownReminder extends Mock implements WindDownReminderStorage {}

class MockDailySteps extends Mock implements StepsService {}

class MockWeek extends Mock implements WeekSummaryService {}

class MockRecorder extends Mock implements WorkoutRecorderService {}

class MockDetection extends Mock implements StrapDetectionService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

/// Stubs every service Today reads and builds the controller over them.
class TodayFixture {
  TodayFixture();

  DayMetric Function(String dayKey) metric = defaultDayMetric;
  SleepDay? sleep = defaultSleep();
  List<ActivityMetric> activities = defaultActivities();

  /// The deleted-sleep list `GET /api/sleep/deleted` serves.
  DeletedSleepList deleted = const DeletedSleepList(count: 0);
  YourNormal? normal = defaultNormal();
  DayNotes? notes = defaultNotes();
  StressDaySummary? stress = defaultStress();
  SleepPlan? plan = defaultSleepPlan();
  bool planFail = false;
  Completer<SleepPlan>? planCompleter;

  StepsDay? stepsDay = defaultSteps();
  WeekSummary? week = defaultWeek();
  WorkoutRecording? liveRecording;
  final recording = Rxn<WorkoutRecording>();

  /// What the strap's workout detection was last set to.
  bool? autoDetect = true;

  /// The live glance controller the page reads; mounted by [put] when set.
  LiveGlanceFixture? liveGlance;

  bool offline = false;
  bool stressFail = false;
  bool pending = false;
  int? battery = 84;
  bool reminderOn = false;
  bool failing = false;
  bool noLastFetch = false;
  WearSegmentsDay? wear;
  StrapBatteryStatus? batteryStatus;

  /// What a [failing] read throws.
  ApiFailureType failureType = ApiFailureType.serverError;
  bool notesFail = false;
  bool bodyFail = false;
  bool historyFail = false;
  Completer<YourNormal>? bodyCompleter;

  String? newestSaved;
  DateTime? lastSyncedAt;

  /// Saved bundles by day, for a cold restart or a stale day. [cachedBundle]
  /// stays the single saved-day shortcut for the older tests.
  Map<String, DayBundle> cachedBundles = {};

  /// When the phone saved the bundles above; defaults to the fixture's now.
  DateTime? cachedSavedAt;

  /// True when the saved bundles were marked stale after an upload.
  bool cachedStale = false;
  String initialDayKey = todayKey;
  DateTime? now;
  bool calendarOpen = false;
  bool bluetoothPrompt = false;
  BandRadioState? bluetooth = BandRadioState.ready;
  DayBundle? cachedBundle;
  StreamController<BandRadioState>? radio;
  StreamController<String>? sleepChanges;
  StreamController<String>? activityChanges;
  StreamController<String>? checkInChanges;
  StreamController<void>? profileChanges;
  StreamController<void>? goalChanges;
  final MockMetrics metrics = MockMetrics();
  final MockSleep sleepService = MockSleep();
  final MockActivities activitiesService = MockActivities();
  final MockNormal normalService = MockNormal();
  final MockNotes notesService = MockNotes();
  final MockTrends trendsService = MockTrends();
  final MockAuth auth = MockAuth();
  final MockBand band = MockBand();
  final MockSync sync = MockSync();
  final MockWear wearService = MockWear();
  final MockCheckIns checkIns = MockCheckIns();
  final MockProfile profile = MockProfile();

  /// Real services for a route test that drives the actual sync stack; the
  /// mocks above stay for tests that only need the page's wiring.
  AuthKeyStorage? authOverride;
  BandSessionService? bandOverride;
  SyncOrchestratorService? syncOverride;

  /// The sync run the page reads; idle when null.
  Rx<SyncRunSnapshot>? syncRun;

  /// The strap state behind a stopped sync; disconnected when null.
  Rx<BandSessionSnapshot>? bandState;
  final MockCache cache = MockCache();
  final MockWindDownReminder reminder = MockWindDownReminder();
  final MockDailySteps stepsService = MockDailySteps();
  final MockWeek weekService = MockWeek();
  final MockRecorder recorder = MockRecorder();
  final MockDetection detection = MockDetection();
  ConnectivityState connectivity = ConnectivityState();
  late final TodayLayoutStorage layout = TodayLayoutStorage(testSettings);
  TodayLayout initialLayout = const TodayLayout();

  /// The day key the controller listens to, on the fixture's clock. A test
  /// moves [now] and calls its `refresh` to cross midnight.
  late final TodayDayKeyService dayKeyService = TodayDayKeyService(
    now: () => _now,
  );

  TodayController? _controller;

  DateTime get _now => now ?? fixedNow();

  TodayController put() {
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((invocation) {
      final from = invocation.namedArguments[#from] as String;
      final to = invocation.namedArguments[#to] as String;
      if (historyFail) return Future.error(StateError('history away'));
      return Future.value(_daysBetween(from, to));
    });
    when(() => metrics.fetchDay(any())).thenAnswer((invocation) async {
      if (pending) return Completer<DayMetric?>().future;
      if (failing) {
        throw ApiException(type: failureType, path: '/api/daily-metrics');
      }
      return metric(invocation.positionalArguments.first as String);
    });
    when(() => sleepService.fetchDay(any())).thenAnswer((invocation) async {
      if (failing) {
        throw ApiException(type: failureType, path: '/api/sleep');
      }
      return sleep;
    });
    when(() => sleepService.fetchDeleted()).thenAnswer((_) async => deleted);
    when(() => activitiesService.fetchDay(any())).thenAnswer((_) async {
      if (failing) {
        throw ApiException(type: failureType, path: '/api/activities');
      }
      return activities;
    });
    when(() => normalService.fetchDay(any())).thenAnswer((_) {
      if (bodyCompleter != null) return bodyCompleter!.future;
      if (bodyFail) {
        return Future<YourNormal>.error(
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/your-normal',
          ),
        );
      }
      return Future.value(normal!);
    });
    when(() => notesService.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return notes!;
    });
    when(() => trendsService.stressDay(any())).thenAnswer((_) {
      if (stressFail) {
        return Future<StressDaySummary>.error(
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/trends/stress',
          ),
        );
      }
      return Future.value(stress ?? defaultStress());
    });
    when(() => auth.readBattery()).thenAnswer((_) async => battery);
    when(() => sync.lastSyncDone).thenAnswer(
      (_) => Rxn<DateTime>(noLastFetch ? null : lastSyncedAt ?? _now),
    );
    when(
      () => wearService.fetch(date: any(named: 'date')),
    ).thenAnswer((_) async => wear ?? const WearSegmentsDay(dayKey: ''));
    when(
      () => band.batteryStatus,
    ).thenReturn(Rxn<StrapBatteryStatus>(batteryStatus));
    when(() => cache.newestDayKey()).thenAnswer((_) async => newestSaved);
    when(() => metrics.server).thenReturn(testServer());
    when(() => cache.bindAccount(any())).thenAnswer((_) async {});
    when(() => cache.read(any())).thenAnswer((invocation) async {
      final key = invocation.positionalArguments.first as String;
      final bundle =
          cachedBundles[key] ?? (key == savedKey ? cachedBundle : null);
      if (bundle == null) return null;
      return SavedDay(
        bundle: bundle,
        savedAt: cachedSavedAt ?? _now,
        stale: cachedStale,
      );
    });
    when(
      () => cache.write(any(), any(), savedAt: any(named: 'savedAt')),
    ).thenAnswer((_) async {});
    when(() => cache.delete(any())).thenAnswer((_) async {});
    when(() => cache.markAllStale()).thenAnswer((_) async {});
    when(
      () => sleepService.changes,
    ).thenAnswer((_) => sleepChanges?.stream ?? const Stream<String>.empty());
    when(() => activitiesService.changes).thenAnswer(
      (_) => activityChanges?.stream ?? const Stream<String>.empty(),
    );
    when(
      () => checkIns.changes,
    ).thenAnswer((_) => checkInChanges?.stream ?? const Stream<String>.empty());
    when(
      () => profile.changes,
    ).thenAnswer((_) => profileChanges?.stream ?? const Stream<void>.empty());
    when(() => band.bluetoothState()).thenAnswer((_) async => bluetooth!);
    when(() => band.connectPhase).thenReturn(Rxn<BandConnectPhase?>(null));
    when(
      () => band.bluetoothChanges,
    ).thenAnswer((_) => radio?.stream ?? const Stream<BandRadioState>.empty());
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    when(() => sync.manualSync()).thenAnswer((_) async {
      if (bluetooth == BandRadioState.off) {
        return const SyncFailed(
          'Bluetooth is off. Turn it on to connect to your strap.',
          cause: SyncFailureCause.bluetoothOff,
        );
      }
      return const SyncNothingNew();
    });
    when(() => sync.turnBluetoothOnAndSync()).thenAnswer(
      (_) async => const SyncFailed(
        'Bluetooth is off. Turn it on to connect to your strap.',
        cause: SyncFailureCause.bluetoothOff,
      ),
    );
    when(() => sync.run).thenReturn(syncRun ?? Rx(const SyncRunSnapshot()));
    when(() => sync.cancelManualResume()).thenAnswer((_) {});
    when(
      () => band.snapshot,
    ).thenReturn(bandState ?? Rx(const BandSessionSnapshot()));
    when(() => sleepService.fetchPlan()).thenAnswer((_) async {
      if (planCompleter != null) return planCompleter!.future;
      if (planFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep-plan',
        );
      }
      return plan ?? const SleepPlan();
    });
    when(() => reminder.enabled).thenReturn(reminderOn.obs);
    when(() => stepsService.fetchDay(any())).thenAnswer((_) async => stepsDay!);
    when(() => weekService.fetchWeek(any())).thenAnswer((_) async => week!);
    when(() => recorder.recording).thenReturn(recording..value = liveRecording);
    when(() => detection.enabled).thenReturn(Rxn(autoDetect));
    final glance = liveGlance;
    if (glance != null) Get.put<LiveGlanceController>(glance.controller);
    connectivity.offline.value = offline;
    layout.pinned.assignAll(initialLayout.pinned);
    layout.hidden.assignAll(initialLayout.hidden);
    final controller = TodayController(
      metrics: metrics,
      sleep: sleepService,
      activities: activitiesService,
      cards: cards,
      auth: authOverride ?? auth,
      band: bandOverride ?? band,
      sync: syncOverride ?? sync,
      cache: cache,
      connectivity: connectivity,
      reminder: reminder,
      layout: layout,
      recorder: recorder,
      detection: detection,
      dayKey: dayKeyService,
      profile: profile,
      checkIns: checkIns,
      goalChanges: goalChanges?.stream,
      initialDayKey: initialDayKey,
      now: () => _now,
    );
    if (calendarOpen) controller.openCalendar();
    if (bluetoothPrompt) controller.bluetoothPromptOpen.value = true;
    _controller = controller;
    return controller;
  }

  late final cards = TodayCardsService(
    normal: normalService,
    notes: notesService,
    trends: trendsService,
    steps: stepsService,
    week: weekService,
    wear: wearService,
  );

  /// The controller built by [put].
  TodayController get controller => _controller!;

  List<DayMetric> _daysBetween(String from, String to) {
    final out = <DayMetric>[];
    var date = dayKeyToDate(from);
    final end = dayKeyToDate(to);
    while (!date.isAfter(end)) {
      out.add(metric(dayKeyFor(date)));
      date = date.add(const Duration(days: 1));
    }
    return out;
  }
}

/// The band of each dot OpenPencil draws, oldest first, for the 28 days before the
/// selected day.
const List<ReadinessBand> _openPencilBands = [
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.low,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.good,
  ReadinessBand.fair,
  ReadinessBand.fair,
  ReadinessBand.good,
  ReadinessBand.good,
];

int _openPencilDaysAfterStart(String dayKey, {String end = todayKey}) =>
    dayKeyToDate(dayKey).difference(dayKeyToDate(shiftDayKey(end, -29))).inDays;

ReadinessBand _openPencilBandFor(String dayKey, {String end = todayKey}) {
  final index = _openPencilDaysAfterStart(dayKey, end: end) - 1;
  if (index < 0 || index >= _openPencilBands.length) return ReadinessBand.fair;
  return _openPencilBands[index];
}

/// The training load that draws [heights] at 1.6 px per unit.
List<double> _openPencilLoads(List<double> heights) => [
  for (final height in heights) height / 1.6,
];

SleepDay _openPencilSleep({
  String dayKey = todayKey,
  required int startDay,
  required int startHour,
  required int startMinute,
  required int endHour,
  required int endMinute,
  required int score,
  required int total,
  required int light,
  required int rem,
  required int deep,
  required int wake,
  int endDay = 30,
  List<SleepStagePoint> stages = const [],
}) => SleepDay(
  dayKey: dayKey,
  main: SleepSession(
    startedAt: _ist(startDay, startHour, startMinute),
    endedAt: _ist(endDay, endHour, endMinute),
    score: score,
    totalMins: total,
    deepMins: deep,
    remMins: rem,
    lightMins: light,
    wakeMins: wake,
    stages: stages,
    stagesTruncated: false,
  ),
  naps: const [],
);

ActivityMetric _openPencilActivity({
  required String name,
  required int hour,
  required int minute,
  required int minutes,
  double? metres,
}) => ActivityMetric(
  id: 'w1796000003',
  kind: ActivityKind.workout,
  dayKey: todayKey,
  startedAt: _ist(30, hour, minute),
  endedAt: _ist(30, hour, minute).add(Duration(minutes: minutes)),
  durationSec: minutes * 60,
  sportType: 1,
  sportName: name,
  hasDetail: true,
  distanceM: metres,
);

YourNormal _openPencilTightNormal({
  required double hrv,
  required double rhr,
  required double temp,
  required double breath,
}) => YourNormal(
  dayKey: todayKey,
  baseline: const YourNormalBaseline(nights: 30, of: 30),
  signals: [
    YourNormalSignal(id: 'hrv', today: hrv, low: 44, high: 68),
    YourNormalSignal(id: 'rhr', today: rhr, low: 49, high: 58),
    YourNormalSignal(id: 'breath', today: breath, low: 13.4, high: 17.2),
    YourNormalSignal(id: 'temp', today: temp, low: -0.3, high: 0.8),
  ],
);

/// Hourly stress from [values], one per hour from 08:00, ending at 21:30 IST
/// on the fixture day. The other hours have no reading.
StressDaySummary _openPencilStress(
  List<double> values, {
  required double average,
  List<double>? halfHours,
  double? sleepAverage,
}) {
  const startHour = 8;
  return StressDaySummary(
    dayKey: todayKey,
    average: average,
    latestAt: _ist(30, startHour + values.length - 1, 30),
    latestValue: values.last,
    halfHours: _openPencilHalfHours(halfHours),
    duringSleep: sleepAverage == null
        ? const StressZoneBreakdown.empty()
        : StressZoneBreakdown(
            minutes: {StressZone.low: 18},
            percent: {StressZone.low: 100},
            average: sleepAverage,
          ),
    hours: [
      for (var hour = 0; hour < 24; hour++)
        StressHourPoint(
          hour: hour,
          value: hour >= startHour && hour - startHour < values.length
              ? values[hour - startHour]
              : null,
        ),
    ],
  );
}

/// The 30 half hours OpenPencil's Evening stress bars cover, 07:00 to 21:30, laid
/// into the full 48-slot day.
List<StressHourPoint> _openPencilHalfHours(List<double>? bars) => [
  for (var index = 0; index < 48; index++)
    StressHourPoint(
      hour: index,
      value: bars != null && index >= 14 && index < 44
          ? bars[index - 14]
          : null,
    ),
];

TodayFixture _openPencilFixture({
  String dayKey = todayKey,
  required int? readiness,
  Verdict? verdict,
  ReadinessStatus status = ReadinessStatus.scored,
  int baselineNights = 30,
  List<double>? stressHours,
  required double? hrv,
  required double rhr,
  required double temp,
  required double breath,
  required int? spo2,
  required List<double> loadHeights,
  required double stress,
  required int kcal,
  required SleepDay sleep,
  required List<ActivityMetric> activities,
  required String note,
  required int battery,
  required int steps,
  double? todayLoad,
  YourNormal? normal,
  List<double>? eveningStress,
  double? sleepStressAvg,
  int? efficiency,
  int? sleepDebt,
}) {
  final loads = _openPencilLoads(loadHeights);
  final fixture = TodayFixture()
    ..stress = stressHours == null
        ? null
        : _openPencilStress(
            stressHours,
            average: stress,
            halfHours: eveningStress,
            sleepAverage: sleepStressAvg,
          )
    ..battery = battery
    ..sleep = sleep
    ..activities = activities
    ..notes = DayNotes(dayKey: dayKey, notes: {TodayController.noteSlot: note});
  if (normal != null) fixture.normal = normal;
  fixture.metric = (key) {
    final offset = _openPencilDaysAfterStart(key, end: dayKey) - (29 - 6);
    final load = offset >= 0 && offset < loads.length ? loads[offset] : 0.0;
    return dayMetric(
      key,
      readiness: key == dayKey ? readiness : 70,
      status: key == dayKey ? status : ReadinessStatus.scored,
      baselineNights: key == dayKey ? baselineNights : 30,
      band: _openPencilBandFor(key, end: dayKey),
      verdict: key == dayKey ? verdict : null,
      hrv: key == dayKey ? hrv : 52,
      restingHr: key == dayKey ? rhr : 54,
      temp: key == dayKey ? temp : 0.1,
      breath: key == dayKey ? breath : 14.2,
      spo2: (key == dayKey ? spo2 : 97)?.toDouble(),
      trainingLoad: key == dayKey ? todayLoad ?? loads.last : load,
      stressAvg: key == dayKey ? stress : 30,
      steps: key == dayKey ? steps : 9000,
      dayCaloriesKcal: key == dayKey ? kcal : 2000,
      sleepEfficiencyPct: key == dayKey ? efficiency : null,
      sleepDebtMin: key == dayKey ? sleepDebt : null,
    );
  };
  return fixture;
}

/// The calm day's hourly means: all in the low zone, so each bar draws pale,
/// and the tallest fills the strip like OpenPencil's 18.
const List<double> _openPencilStressCalm = [
  7,
  8,
  6,
  9,
  12,
  15,
  11,
  9,
  13,
  18,
  14,
  10,
  8,
  7,
];

/// The off day's hourly means: all in the medium zone, so each bar draws the
/// firmer grey, kept in proportion to OpenPencil's bar heights.
const List<double> _openPencilStressOff = [
  48.6,
  52.4,
  41,
  60,
  67.6,
  56.2,
  63.8,
  79,
  67.6,
  52.4,
  48.6,
  60,
  44.8,
  41,
];

/// The moderate day's hourly means: the low zone, matching OpenPencil's bar heights.
const List<double> _openPencilStressModerate = [
  7,
  8,
  6,
  9,
  12,
  15,
  11,
  9,
  13,
  18,
  14,
  10,
  8,
  7,
];

TodayFixture openPencilGoodMorning({
  int readiness = 84,
  int battery = 84,
  int? efficiency,
  List<double>? eveningStress,
  double? sleepStressAvg,
}) => _openPencilFixture(
  readiness: readiness,
  verdict: Verdict.push,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _openPencilStressCalm,
  kcal: 2480,
  battery: battery,
  steps: 11240,
  todayLoad: 12.4,
  note: 'you today',
  efficiency: efficiency,
  eveningStress: eveningStress,
  sleepStressAvg: sleepStressAvg,
  sleep: _openPencilSleep(
    startDay: 29,
    startHour: 22,
    startMinute: 58,
    endHour: 6,
    endMinute: 44,
    score: 86,
    total: 466,
    light: 231,
    rem: 112,
    deep: 97,
    wake: 26,
  ),
  activities: [
    _openPencilActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _openPencilActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// OpenPencil's Evening strip plots 0 to 100 over its 34 px row, so a bar height
/// maps back to the stress value OpenPencil coloured it by.
List<double> _openPencilEveningValues(List<double> heights) => [
  for (final height in heights) height * 100 / 34,
];

/// OpenPencil's Evening bar heights, 07:00 to 21:30, on the calm day.
const List<double> _openPencilEveningCalm = [
  9,
  10,
  7,
  12,
  17,
  22,
  15,
  12,
  19,
  26,
  20,
  14,
  10,
  9,
  10,
  15,
  12,
  19,
  24,
  17,
  14,
  10,
  12,
  10,
  9,
  10,
  14,
  12,
  9,
  7,
];

/// OpenPencil's Evening bar heights, 07:00 to 21:30, on the off day.
const List<double> _openPencilEveningOff = [
  12,
  14,
  10,
  15,
  19,
  24,
  20,
  17,
  22,
  27,
  24,
  19,
  15,
  14,
  15,
  19,
  17,
  22,
  26,
  20,
  17,
  14,
  15,
  12,
  14,
  15,
  17,
  14,
  12,
  10,
];

/// The four awakenings the Evening debt frame counts.
List<SleepStagePoint> _openPencilWakes(int count) => [
  for (var index = 0; index < count; index++)
    SleepStagePoint(
      start: _ist(30, 1 + index, 30),
      end: _ist(30, 1 + index, 40),
      type: 7,
    ),
];

/// The strap's low level and the offline phone: the good morning page under
/// one banner, at the numbers OpenPencil's edge frames draw.
TodayFixture openPencilBatteryLow() =>
    openPencilGoodMorning(readiness: 78, battery: 15);

/// 24: the populated day kept under the failed-sync banner, with the last
/// confirmed sync at 07:42.
TodayFixture openPencilSyncFailedKeptDay() => openPencilGoodMorning()
  ..lastSyncedAt = istAt(7, 42)
  ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('Stopped')))
  ..bandState = Rx(
    const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
  );

TodayFixture openPencilOffline() =>
    openPencilGoodMorning(readiness: 78)..offline = true;

/// The Evening edges at the same 21:35 clock: the day is still loading, its
/// load failed, it has no data, or the phone is on its saved plan.
TodayFixture openPencilEveningLoading() => TodayFixture()
  ..now = istAt(21, 35)
  ..pending = true;

TodayFixture openPencilEveningFailedToLoad() => TodayFixture()
  ..now = istAt(21, 35)
  ..failing = true
  ..stressFail = true;

TodayFixture openPencilEveningNoData() =>
    openPencilNoData()..now = istAt(21, 35);

TodayFixture openPencilEveningOffline() => TodayFixture()
  ..now = istAt(21, 35)
  ..offline = true
  ..metric = ((key) => DayMetric(dayKey: key))
  ..sleep = null
  ..activities = []
  ..notes = const DayNotes(dayKey: todayKey, notes: {});

/// The Evening from three hours out: the wind down in 35 minutes.
TodayFixture openPencilEveningWindDownSoon() {
  final fixture = openPencilGoodMorning(
    efficiency: 95,
    eveningStress: _openPencilEveningValues(_openPencilEveningCalm),
    sleepStressAvg: 18,
  );
  fixture.now = istAt(21, 35);
  return fixture;
}

/// The Evening at lights out: the wind down now, with the night's debt.
TodayFixture openPencilEveningWindDownNow() {
  final fixture = _openPencilFixture(
    dayKey: '2026-12-03',
    readiness: 28,
    verdict: Verdict.rest,
    hrv: 31,
    rhr: 62,
    temp: 0.7,
    breath: 16.1,
    spo2: 96,
    loadHeights: const [4, 4, 7, 4, 6, 4, 5],
    stress: 41,
    stressHours: _openPencilStressOff,
    eveningStress: _openPencilEveningValues(_openPencilEveningOff),
    sleepStressAvg: 18,
    kcal: 1910,
    battery: 61,
    steps: 3410,
    todayLoad: 3.2,
    note: 'woke 4\u00d7',
    sleepDebt: 115,
    sleep: _openPencilSleep(
      dayKey: '2026-12-03',
      startDay: 3,
      startHour: 0,
      startMinute: 48,
      endHour: 6,
      endMinute: 50,
      endDay: 3,
      score: 58,
      total: 362,
      light: 169,
      rem: 75,
      deep: 83,
      wake: 35,
      stages: _openPencilWakes(4),
    ),
    activities: [
      _openPencilActivity(
        name: 'Walking',
        hour: 12,
        minute: 40,
        minutes: 20,
        metres: 2100,
      ),
    ],
  );
  fixture.now = istAt(22, 45, month: 12, day: 3);
  fixture.initialDayKey = '2026-12-03';
  return fixture;
}

TodayFixture openPencilOffMorning() => _openPencilFixture(
  readiness: 28,
  verdict: Verdict.rest,
  hrv: 31,
  rhr: 62,
  temp: 0.7,
  breath: 16.1,
  spo2: 96,
  loadHeights: const [4, 4, 7, 4, 6, 4, 5],
  stress: 41,
  stressHours: _openPencilStressOff,
  kcal: 1910,
  battery: 61,
  steps: 3410,
  todayLoad: 3.2,
  note: 'woke 4\u00d7',
  normal: _openPencilTightNormal(hrv: 31, rhr: 62, temp: 0.7, breath: 16.1),
  sleep: _openPencilSleep(
    startDay: 30,
    startHour: 0,
    startMinute: 48,
    endHour: 6,
    endMinute: 50,
    score: 58,
    total: 362,
    light: 169,
    rem: 75,
    deep: 83,
    wake: 35,
  ),
  activities: [
    _openPencilActivity(name: 'Walking', hour: 12, minute: 40, minutes: 20),
  ],
);

TodayFixture openPencilModerate() => _openPencilFixture(
  readiness: 72,
  verdict: Verdict.train,
  hrv: 44,
  rhr: 57,
  temp: 0.2,
  breath: 14.8,
  spo2: 97,
  loadHeights: const [11, 7, 13, 9, 18, 11, 15],
  stress: 37,
  stressHours: _openPencilStressModerate,
  kcal: 2210,
  battery: 84,
  steps: 8420,
  todayLoad: 9.8,
  note: 'steady',
  sleep: _openPencilSleep(
    startDay: 29,
    startHour: 23,
    startMinute: 20,
    endHour: 6,
    endMinute: 32,
    score: 74,
    total: 432,
    light: 214,
    rem: 104,
    deep: 90,
    wake: 24,
  ),
  activities: [
    _openPencilActivity(
      name: 'Ride',
      hour: 17,
      minute: 20,
      minutes: 48,
      metres: 12000,
    ),
    _openPencilActivity(name: 'Walking', hour: 8, minute: 5, minutes: 22),
  ],
);

/// 04: every call fails, two days after the last good day.
TodayFixture openPencilFailedToLoad() => TodayFixture()
  ..failing = true
  ..stressFail = true
  ..battery = 61
  ..newestSaved = savedKey
  ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2));

/// 06: the day exists but carries no data.
TodayFixture openPencilNoData() => TodayFixture()
  ..metric = ((key) => DayMetric(dayKey: key))
  ..sleep = null
  ..activities = []
  ..notes = const DayNotes(dayKey: todayKey, notes: {})
  ..stressFail = true;

/// 07: the baseline is still learning.
TodayFixture openPencilBaselineLearning() => _openPencilFixture(
  readiness: null,
  verdict: null,
  status: ReadinessStatus.calibrating,
  baselineNights: 3,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _openPencilStressModerate,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'steady',
  sleep: _openPencilSleep(
    startDay: 29,
    startHour: 22,
    startMinute: 58,
    endHour: 6,
    endMinute: 44,
    score: 86,
    total: 466,
    light: 231,
    rem: 112,
    deep: 97,
    wake: 26,
  ),
  activities: [
    _openPencilActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _openPencilActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 08: the day has no score, its bands still draw.
TodayFixture openPencilNoReadiness() => _openPencilFixture(
  readiness: null,
  verdict: null,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _openPencilStressModerate,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'steady',
  sleep: _openPencilSleep(
    startDay: 29,
    startHour: 22,
    startMinute: 58,
    endHour: 6,
    endMinute: 44,
    score: 86,
    total: 466,
    light: 231,
    rem: 112,
    deep: 97,
    wake: 26,
  ),
  activities: [
    _openPencilActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _openPencilActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 09: the night has no session, so the sleep card says so.
TodayFixture openPencilNoSleep() => openPencilGoodMorning()
  ..sleep = null
  ..notes = const DayNotes(
    dayKey: todayKey,
    notes: {TodayController.noteSlot: 'no night'},
  );

/// 10: the day has no workout at all.
TodayFixture openPencilNoActivities() =>
    openPencilGoodMorning()..activities = [];

/// 11: two of the overnight readings are missing.
TodayFixture openPencilPartialSignals() => _openPencilFixture(
  readiness: 74,
  verdict: Verdict.train,
  hrv: null,
  rhr: 57,
  temp: 0.2,
  breath: 14.8,
  spo2: null,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _openPencilStressCalm,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'you today',
  sleep: _openPencilSleep(
    startDay: 29,
    startHour: 22,
    startMinute: 58,
    endHour: 6,
    endMinute: 44,
    score: 86,
    total: 466,
    light: 231,
    rem: 112,
    deep: 97,
    wake: 26,
  ),
  activities: [
    _openPencilActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _openPencilActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 12: the newest saved day is Saturday's and the last sync is two days old.
TodayFixture openPencilStale() =>
    _openPencilFixture(
        dayKey: savedKey,
        readiness: 72,
        verdict: Verdict.train,
        hrv: 49,
        rhr: 55,
        temp: 0.2,
        breath: 14.5,
        spo2: 97,
        loadHeights: const [11, 9, 4, 7, 6, 9, 7],
        stress: 37,
        stressHours: _openPencilStressModerate,
        kcal: 2240,
        battery: 84,
        steps: 9880,
        todayLoad: 10.8,
        note: 'stale',
        sleep: _openPencilSleep(
          dayKey: savedKey,
          startDay: 27,
          startHour: 23,
          startMinute: 10,
          endHour: 6,
          endMinute: 30,
          score: 81,
          total: 440,
          light: 231,
          rem: 112,
          deep: 97,
          wake: 26,
        ),
        activities: [
          _openPencilActivity(
            name: 'Running',
            hour: 7,
            minute: 40,
            minutes: 38,
            metres: 5200,
          ),
        ],
      )
      ..newestSaved = savedKey
      ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2));

/// 13: the page is showing Saturday 28 November.
TodayFixture openPencilPastDay() => _openPencilFixture(
  dayKey: savedKey,
  readiness: 82,
  verdict: Verdict.push,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [9, 13, 8, 15, 11, 19, 10],
  stress: 29,
  stressHours: _openPencilStressCalm,
  kcal: 2240,
  battery: 84,
  steps: 9880,
  todayLoad: 10.8,
  note: 'you today',
  sleep: _openPencilSleep(
    dayKey: savedKey,
    startDay: 27,
    startHour: 23,
    startMinute: 10,
    endHour: 6,
    endMinute: 30,
    score: 81,
    total: 440,
    light: 231,
    rem: 112,
    deep: 97,
    wake: 26,
  ),
  activities: [
    _openPencilActivity(
      name: 'Running',
      hour: 7,
      minute: 40,
      minutes: 39,
      metres: 6000,
    ),
    _openPencilActivity(name: 'Walking', hour: 18, minute: 30, minutes: 24),
  ],
)..initialDayKey = savedKey;

/// 14: the calendar sheet over the first of December.
TodayFixture openPencilCalendarSheet() {
  const sheetDayKey = '2026-12-01';
  return _openPencilFixture(
      dayKey: sheetDayKey,
      readiness: 84,
      verdict: Verdict.push,
      hrv: 52,
      rhr: 54,
      temp: 0.1,
      breath: 14.2,
      spo2: 97,
      loadHeights: const [7, 11, 4, 15, 10, 20, 13],
      stress: 32,
      stressHours: _openPencilStressCalm,
      kcal: 2480,
      battery: 84,
      steps: 11240,
      todayLoad: 12.4,
      note: 'you today',
      sleep: _openPencilSleep(
        dayKey: sheetDayKey,
        startDay: 30,
        startHour: 22,
        startMinute: 58,
        endHour: 6,
        endMinute: 44,
        score: 86,
        total: 466,
        light: 231,
        rem: 112,
        deep: 97,
        wake: 26,
      ),
      activities: [
        _openPencilActivity(
          name: 'Running',
          hour: 7,
          minute: 10,
          minutes: 42,
          metres: 6100,
        ),
        _openPencilActivity(
          name: 'Walking',
          hour: 18,
          minute: 5,
          minutes: 35,
          metres: 1200,
        ),
      ],
    )
    ..now = DateTime.utc(2026, 12, 1, 4, 30)
    ..initialDayKey = sheetDayKey
    ..calendarOpen = true;
}

/// 15: the sync asked for Bluetooth and the phone's radio is off.
TodayFixture openPencilBluetoothOff() =>
    openPencilGoodMorning()..bluetoothPrompt = true;

/// 16: the vitals card is still waiting on its own request.
TodayFixture openPencilBodyLoading() =>
    openPencilGoodMorning()..bodyCompleter = Completer<YourNormal>();

/// 17: the vitals request failed on its own.
TodayFixture openPencilBodyError() => openPencilGoodMorning()..bodyFail = true;
