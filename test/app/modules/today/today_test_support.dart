import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';

import '../../../support/memory_store.dart';

const String todayKey = '2026-11-30';
const String yesterdayKey = '2026-11-29';
const String savedKey = '2026-11-28';

/// 10:00 on Monday 30 November 2026, IST.
DateTime fixedNow() => DateTime.utc(2026, 11, 30, 4, 30);

/// The UTC instant for [hour]:[minute] IST on [day] of [month] 2026.
DateTime istAt(int hour, int minute, {int month = 11, int day = 30}) =>
    DateTime.utc(2026, month, day, hour, minute).subtract(
      const Duration(hours: 5, minutes: 30),
    );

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

/// The plan Pen's Evening frames count down to: lights out 22:45 with a
/// 35 minute wind down from 22:10.
SleepPlan defaultSleepPlan() => const SleepPlan(
  sleepNeedMin: 480,
  wakeWeekday: '06:30',
  wakeWeekend: '07:30',
  daysMask: '1111111',
  windDownLeadMin: 35,
  bedtime: '22:45',
);

EnergyDay defaultEnergy() => const EnergyDay(
  dayKey: todayKey,
  now: 58,
  recharged: 54,
  drained: 26,
  rechargeSplit: EnergyRechargeSplit(sleep: 48, calmRest: 6),
  drainSplit: EnergyDrainSplit(movement: 14, stress: 8, awake: 4),
  workoutProjection: EnergyWorkoutProjection(
    sportId: 'run',
    steps: 5000,
    workoutsCounted: 12,
  ),
);

StepsDay defaultSteps() => const StepsDay(
  dayKey: todayKey,
  goal: 8000,
  usualByNow: 6100,
);

RecoveryTime defaultRecovery() => const RecoveryTime(
  dayKey: todayKey,
  hoursLeft: 18,
  recovered: false,
);

WeekSummary defaultWeek() => const WeekSummary(
  weekStart: '2026-11-30',
  days: [
    WeekSummaryDay(
      dayKey: todayKey,
      recorded: true,
      steps: 9210,
      goalMet: true,
      activeMin: 62,
      workouts: 1,
      asleepAfter: '22:45',
    ),
  ],
  lastWeek: WeekSummaryLastWeek(
    steps: 61200,
    activeMin: 380,
    workouts: 5,
  ),
);

RegularityDay defaultRegularity() => const RegularityDay(
  dayKey: todayKey,
  index: 86,
  nightsUsed: 7,
  usual: RegularityUsual(onset: '22:45', wake: '06:45'),
);

MetricDaySummary defaultHeartRate() => MetricDaySummary(
  dayKey: todayKey,
  value: 56,
  average: 62,
  points: 1200,
  latestAt: _ist(30, 13, 10),
);

/// Twelve runs at 17:45, so Running is the usual sport and its start.
List<ActivityMetric> defaultRecentActivities() => [
  for (var i = 0; i < 12; i++)
    ActivityMetric(
      kind: ActivityKind.workout,
      dayKey: dayKeyFor(_ist(30 - i * 2, 17, 45)),
      startedAt: _ist(30 - i * 2, 17, 45),
      endedAt: _ist(30 - i * 2, 18, 30),
      durationSec: 2700,
      sportType: 2,
      sportName: 'Running',
      hasDetail: true,
      distanceM: 6100,
    ),
];

/// The newest workout's detail, with most of its time in zone 3.
ActivityDetail defaultWorkoutDetail() => ActivityDetail(
  kind: ActivityKind.workout,
  dayKey: todayKey,
  startedAt: _ist(30, 18, 5),
  endedAt: _ist(30, 18, 40),
  durationSec: 2100,
  sportType: 1,
  sportName: 'Walking',
  hasDetail: true,
  zones: const [
    ActivityZone(zone: 2, sec: 300),
    ActivityZone(zone: 3, sec: 1500),
    ActivityZone(zone: 4, sec: 300),
  ],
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
StressDaySummary defaultStress() => _penStress(const [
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

class MockSync extends Mock implements SyncOrchestratorService {}

class MockCache extends Mock implements DailyBundleCacheStorage {}

class MockConfig extends Mock implements ApiConfigStorage {}

class MockWindDownReminder extends Mock implements WindDownReminderStorage {}

class MockEnergy extends Mock implements EnergyService {}

class MockDailySteps extends Mock implements StepsService {}

class MockRecovery extends Mock implements RecoveryTimeService {}

class MockWeek extends Mock implements WeekSummaryService {}

class MockHealth extends Mock implements HealthMetricsService {}

class MockLiveHr extends Mock implements LiveHrService {}

class MockRecorder extends Mock implements WorkoutRecorderService {}

/// Stubs every service Today reads and builds the controller over them.
class TodayFixture {
  TodayFixture();

  DayMetric Function(String dayKey) metric = defaultDayMetric;
  SleepDay? sleep = defaultSleep();
  List<ActivityMetric> activities = defaultActivities();
  YourNormal? normal = defaultNormal();
  DayNotes? notes = defaultNotes();
  StressDaySummary? stress = defaultStress();
  SleepPlan? plan = defaultSleepPlan();
  bool planFail = false;
  Completer<SleepPlan>? planCompleter;

  EnergyDay? energy = defaultEnergy();
  StepsDay? stepsDay = defaultSteps();
  RecoveryTime? recovery = defaultRecovery();
  WeekSummary? week = defaultWeek();
  RegularityDay? regularity = defaultRegularity();
  MetricDaySummary? heartRate = defaultHeartRate();
  List<ActivityMetric> recent = defaultRecentActivities();
  ActivityDetail? detail = defaultWorkoutDetail();
  int? liveBpm;
  WorkoutRecording? liveRecording;
  bool momentsFail = false;

  bool apiMissing = false;
  bool offline = false;
  final Map<String, DayBundle> savedBundles = {};
  bool stressFail = false;
  bool pending = false;
  int battery = 84;
  bool reminderOn = false;
  bool failing = false;
  bool notesFail = false;
  bool bodyFail = false;
  Completer<YourNormal>? bodyCompleter;

  String? newestSaved;
  DateTime? lastSyncedAt;
  String initialDayKey = todayKey;
  DateTime? now;
  bool calendarOpen = false;
  bool bluetoothPrompt = false;
  BandRadioState? bluetooth = BandRadioState.ready;
  DayBundle? cachedBundle;
  StreamController<BandRadioState>? radio;

  final MockMetrics metrics = MockMetrics();
  final MockSleep sleepService = MockSleep();
  final MockActivities activitiesService = MockActivities();
  final MockNormal normalService = MockNormal();
  final MockNotes notesService = MockNotes();
  final MockTrends trendsService = MockTrends();
  final MockAuth auth = MockAuth();
  final MockBand band = MockBand();
  final MockSync sync = MockSync();

  /// The sync run the page reads; idle when null.
  Rx<SyncRunSnapshot>? syncRun;

  /// The strap state behind a stopped sync; disconnected when null.
  Rx<BandSessionSnapshot>? bandState;
  final MockCache cache = MockCache();
  final MockConfig config = MockConfig();
  final MockWindDownReminder reminder = MockWindDownReminder();
  final MockEnergy energyService = MockEnergy();
  final MockDailySteps stepsService = MockDailySteps();
  final MockRecovery recoveryService = MockRecovery();
  final MockWeek weekService = MockWeek();
  final MockHealth healthService = MockHealth();
  final MockLiveHr liveHr = MockLiveHr();
  final MockRecorder recorder = MockRecorder();
  final ConnectivityState connectivity = ConnectivityState();
  final MemoryStore layoutStore = MemoryStore();
  late final TodayLayoutStorage layout = TodayLayoutStorage(layoutStore);
  TodayLayout initialLayout = const TodayLayout();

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
      return Future.value(_daysBetween(from, to));
    });
    when(() => metrics.fetchDay(any())).thenAnswer((invocation) async {
      if (pending) return Completer<DayMetric?>().future;
      if (failing) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        );
      }
      return metric(invocation.positionalArguments.first as String);
    });
    when(() => sleepService.fetchDay(any())).thenAnswer((invocation) async {
      if (failing) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        );
      }
      return sleep;
    });
    when(() => activitiesService.fetchDay(any())).thenAnswer((_) async {
      if (failing) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        );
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
    when(() => auth.readLastFetchAt()).thenAnswer((_) async {
      return lastSyncedAt ?? _now;
    });
    when(() => cache.newestDayKey()).thenAnswer((_) async => newestSaved);
    when(() => cache.read(any())).thenAnswer((invocation) async {
      final key = invocation.positionalArguments.first as String;
      final saved = savedBundles[key];
      if (saved != null) return saved;
      return key == savedKey ? cachedBundle : null;
    });
    when(() => cache.write(any(), any())).thenAnswer((_) async {});
    when(() => config.isConfigured()).thenAnswer((_) async => !apiMissing);
    when(() => band.bluetoothState()).thenAnswer((_) async => bluetooth!);
    when(
      () => band.bluetoothChanges,
    ).thenAnswer((_) => radio?.stream ?? const Stream<BandRadioState>.empty());
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    when(() => sync.run).thenReturn(syncRun ?? Rx(const SyncRunSnapshot()));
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
    when(() => energyService.fetchDay(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/energy',
        );
      }
      return energy!;
    });
    when(() => stepsService.fetchDay(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/steps',
        );
      }
      return stepsDay!;
    });
    when(() => recoveryService.fetchDay(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/recovery-time',
        );
      }
      return recovery!;
    });
    when(() => weekService.fetchWeek(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/week-summary',
        );
      }
      return week!;
    });
    when(() => healthService.fetchRegularity(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/regularity',
        );
      }
      return regularity!;
    });
    when(() => trendsService.heartRateDay(any())).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/trends/heart-rate',
        );
      }
      return heartRate!;
    });
    when(
      () => activitiesService.fetchRange(any(), any()),
    ).thenAnswer((_) async {
      if (momentsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        );
      }
      return recent;
    });
    when(() => activitiesService.fetchDetail(any())).thenAnswer((_) async {
      final loaded = detail;
      if (loaded == null) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities/1',
        );
      }
      return loaded;
    });
    when(() => recorder.recording).thenReturn(Rxn(liveRecording));
    when(() => liveHr.state).thenReturn(
      LiveHrState(
        phase: liveBpm == null ? LiveHrPhase.idle : LiveHrPhase.fresh,
        bpm: liveBpm,
      ).obs,
    );
    connectivity.offline.value = offline;
    layout.pinned.assignAll(initialLayout.pinned);
    layout.hidden.assignAll(initialLayout.hidden);
    final controller = TodayController(
      metrics: metrics,
      sleep: sleepService,
      activities: activitiesService,
      normal: normalService,
      notes: notesService,
      trends: trendsService,
      auth: auth,
      band: band,
      sync: sync,
      cache: cache,
      config: config,
      connectivity: connectivity,
      reminder: reminder,
      layout: layout,
      energy: energyService,
      dailySteps: stepsService,
      recovery: recoveryService,
      week: weekService,
      health: healthService,
      liveHr: liveHr,
      recorder: recorder,
      initialDayKey: initialDayKey,
      now: () => _now,
    );
    if (calendarOpen) controller.openCalendar();
    if (bluetoothPrompt) controller.bluetoothPromptOpen.value = true;
    _controller = controller;
    return controller;
  }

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

/// The band of each dot Pen draws, oldest first, for the 28 days before the
/// selected day.
const List<ReadinessBand> _penBands = [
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

int _penDaysAfterStart(String dayKey, {String end = todayKey}) => dayKeyToDate(
  dayKey,
).difference(dayKeyToDate(shiftDayKey(end, -29))).inDays;

ReadinessBand _penBandFor(String dayKey, {String end = todayKey}) {
  final index = _penDaysAfterStart(dayKey, end: end) - 1;
  if (index < 0 || index >= _penBands.length) return ReadinessBand.fair;
  return _penBands[index];
}

/// The training load that draws [heights] at 1.6 px per unit.
List<double> _penLoads(List<double> heights) => [
  for (final height in heights) height / 1.6,
];

SleepDay _penSleep({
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

ActivityMetric _penActivity({
  required String name,
  required int hour,
  required int minute,
  required int minutes,
  double? metres,
}) => ActivityMetric(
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

YourNormal _penTightNormal({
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
StressDaySummary _penStress(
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
    halfHours: _penHalfHours(halfHours),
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

/// The 30 half hours Pen's Evening stress bars cover, 07:00 to 21:30, laid
/// into the full 48-slot day.
List<StressHourPoint> _penHalfHours(List<double>? bars) => [
  for (var index = 0; index < 48; index++)
    StressHourPoint(
      hour: index,
      value: bars != null && index >= 14 && index < 44
          ? bars[index - 14]
          : null,
    ),
];

TodayFixture _penFixture({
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
  final loads = _penLoads(loadHeights);
  final fixture = TodayFixture()
    ..stress = stressHours == null
        ? null
        : _penStress(
            stressHours,
            average: stress,
            halfHours: eveningStress,
            sleepAverage: sleepStressAvg,
          )
    ..battery = battery
    ..sleep = sleep
    ..activities = activities
    ..notes = DayNotes(
      dayKey: dayKey,
      notes: {TodayController.noteSlot: note},
    );
  if (normal != null) fixture.normal = normal;
  fixture.metric = (key) {
    final offset = _penDaysAfterStart(key, end: dayKey) - (29 - 6);
    final load = offset >= 0 && offset < loads.length ? loads[offset] : 0.0;
    return dayMetric(
      key,
      readiness: key == dayKey ? readiness : 70,
      status: key == dayKey ? status : ReadinessStatus.scored,
      baselineNights: key == dayKey ? baselineNights : 30,
      band: _penBandFor(key, end: dayKey),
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
/// and the tallest fills the strip like Pen's 18.
const List<double> _penStressCalm = [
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
/// firmer grey, kept in proportion to Pen's bar heights.
const List<double> _penStressOff = [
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

/// The moderate day's hourly means: the low zone, matching Pen's bar heights.
const List<double> _penStressModerate = [7, 8, 6, 9, 12, 15, 11, 9, 13, 18, 14, 10, 8, 7];

TodayFixture penGoodMorning({
  int readiness = 84,
  int battery = 84,
  int? efficiency,
  List<double>? eveningStress,
  double? sleepStressAvg,
}) => _penFixture(
  readiness: readiness,
  verdict: Verdict.push,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _penStressCalm,
  kcal: 2480,
  battery: battery,
  steps: 11240,
  todayLoad: 12.4,
  note: 'you today',
  efficiency: efficiency,
  eveningStress: eveningStress,
  sleepStressAvg: sleepStressAvg,
  sleep: _penSleep(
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
    _penActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _penActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// Pen's Evening strip plots 0 to 100 over its 34 px row, so a bar height
/// maps back to the stress value Pen coloured it by.
List<double> _penEveningValues(List<double> heights) => [
  for (final height in heights) height * 100 / 34,
];

/// Pen's Evening bar heights, 07:00 to 21:30, on the calm day.
const List<double> _penEveningCalm = [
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

/// Pen's Evening bar heights, 07:00 to 21:30, on the off day.
const List<double> _penEveningOff = [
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
List<SleepStagePoint> _penWakes(int count) => [
  for (var index = 0; index < count; index++)
    SleepStagePoint(
      start: _ist(30, 1 + index, 30),
      end: _ist(30, 1 + index, 40),
      type: 7,
    ),
];

/// The strap's low level and the offline phone: the good morning page under
/// one banner, at the numbers Pen's edge frames draw.
TodayFixture penBatteryLow() => penGoodMorning(readiness: 78, battery: 15);

TodayFixture penOffline() => penGoodMorning(readiness: 78)..offline = true;

/// The Evening edges at the same 21:35 clock: the day is still loading, its
/// load failed, it has no data, or the phone is on its saved plan.
TodayFixture penEveningLoading() => TodayFixture()
  ..now = istAt(21, 35)
  ..pending = true;

TodayFixture penEveningFailedToLoad() => TodayFixture()
  ..now = istAt(21, 35)
  ..failing = true
  ..stressFail = true;

TodayFixture penEveningNoData() => penNoData()..now = istAt(21, 35);

TodayFixture penEveningOffline() => TodayFixture()
  ..now = istAt(21, 35)
  ..offline = true
  ..metric = ((key) => DayMetric(dayKey: key))
  ..sleep = null
  ..activities = []
  ..notes = const DayNotes(dayKey: todayKey, notes: {});

/// The Evening from three hours out: the wind down in 35 minutes.
TodayFixture penEveningWindDownSoon() {
  final fixture = penGoodMorning(
    efficiency: 95,
    eveningStress: _penEveningValues(_penEveningCalm),
    sleepStressAvg: 18,
  );
  fixture.now = istAt(21, 35);
  return fixture;
}

/// The Evening at lights out: the wind down now, with the night's debt.
TodayFixture penEveningWindDownNow() {
  final fixture = _penFixture(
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
    stressHours: _penStressOff,
    eveningStress: _penEveningValues(_penEveningOff),
    sleepStressAvg: 18,
    kcal: 1910,
    battery: 61,
    steps: 3410,
    todayLoad: 3.2,
    note: 'woke 4\u00d7',
    sleepDebt: 115,
    sleep: _penSleep(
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
      stages: _penWakes(4),
    ),
    activities: [
      _penActivity(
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

TodayFixture penOffMorning() => _penFixture(
  readiness: 28,
  verdict: Verdict.rest,
  hrv: 31,
  rhr: 62,
  temp: 0.7,
  breath: 16.1,
  spo2: 96,
  loadHeights: const [4, 4, 7, 4, 6, 4, 5],
  stress: 41,
  stressHours: _penStressOff,
  kcal: 1910,
  battery: 61,
  steps: 3410,
  todayLoad: 3.2,
  note: 'woke 4\u00d7',
  normal: _penTightNormal(hrv: 31, rhr: 62, temp: 0.7, breath: 16.1),
  sleep: _penSleep(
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
    _penActivity(name: 'Walking', hour: 12, minute: 40, minutes: 20),
  ],
);

TodayFixture penModerate() => _penFixture(
  readiness: 72,
  verdict: Verdict.train,
  hrv: 44,
  rhr: 57,
  temp: 0.2,
  breath: 14.8,
  spo2: 97,
  loadHeights: const [11, 7, 13, 9, 18, 11, 15],
  stress: 37,
  stressHours: _penStressModerate,
  kcal: 2210,
  battery: 84,
  steps: 8420,
  todayLoad: 9.8,
  note: 'steady',
  sleep: _penSleep(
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
    _penActivity(
      name: 'Ride',
      hour: 17,
      minute: 20,
      minutes: 48,
      metres: 12000,
    ),
    _penActivity(name: 'Walking', hour: 8, minute: 5, minutes: 22),
  ],
);

/// 04: every call fails, two days after the last good day.
TodayFixture penFailedToLoad() => TodayFixture()
  ..failing = true
  ..stressFail = true
  ..battery = 61
  ..newestSaved = savedKey
  ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2));

/// 05: no Cloud API configured, the phone's saved days still draw.
TodayFixture penCloudApiNotSet() {
  final fixture = penGoodMorning()..apiMissing = true;
  for (var index = 0; index < TodayController.dotCount; index++) {
    final key = shiftDayKey(todayKey, -index);
    fixture.savedBundles[key] = DayBundle(day: fixture.metric(key));
  }
  fixture.savedBundles[todayKey] = DayBundle(
    day: fixture.metric(todayKey),
    sleep: fixture.sleep,
    activities: fixture.activities,
  );
  return fixture;
}

/// 06: the day exists but carries no data.
TodayFixture penNoData() => TodayFixture()
  ..metric = ((key) => DayMetric(dayKey: key))
  ..sleep = null
  ..activities = []
  ..notes = const DayNotes(dayKey: todayKey, notes: {})
  ..stressFail = true;

/// 07: the baseline is still learning.
TodayFixture penBaselineLearning() => _penFixture(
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
  stressHours: _penStressModerate,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'steady',
  sleep: _penSleep(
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
    _penActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _penActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 08: the day has no score, its bands still draw.
TodayFixture penNoReadiness() => _penFixture(
  readiness: null,
  verdict: null,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _penStressModerate,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'steady',
  sleep: _penSleep(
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
    _penActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _penActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 09: the night has no session, so the sleep card says so.
TodayFixture penNoSleep() => penGoodMorning()
  ..sleep = null
  ..notes = const DayNotes(
    dayKey: todayKey,
    notes: {TodayController.noteSlot: 'no night'},
  );

/// 10: the day has no workout at all.
TodayFixture penNoActivities() => penGoodMorning()..activities = [];

/// 11: two of the overnight readings are missing.
TodayFixture penPartialSignals() => _penFixture(
  readiness: 74,
  verdict: Verdict.train,
  hrv: null,
  rhr: 57,
  temp: 0.2,
  breath: 14.8,
  spo2: null,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
  stressHours: _penStressCalm,
  kcal: 2480,
  battery: 84,
  steps: 11240,
  todayLoad: 12.4,
  note: 'you today',
  sleep: _penSleep(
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
    _penActivity(
      name: 'Running',
      hour: 7,
      minute: 10,
      minutes: 42,
      metres: 6100,
    ),
    _penActivity(
      name: 'Walking',
      hour: 18,
      minute: 5,
      minutes: 35,
      metres: 1200,
    ),
  ],
);

/// 12: the newest saved day is Saturday's and the last sync is two days old.
TodayFixture penStale() =>
    _penFixture(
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
        stressHours: _penStressModerate,
        kcal: 2240,
        battery: 84,
        steps: 9880,
        todayLoad: 10.8,
        note: 'stale',
        sleep: _penSleep(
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
          _penActivity(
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
TodayFixture penPastDay() =>
    _penFixture(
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
        stressHours: _penStressCalm,
        kcal: 2240,
        battery: 84,
        steps: 9880,
        todayLoad: 10.8,
        note: 'you today',
        sleep: _penSleep(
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
          _penActivity(
            name: 'Running',
            hour: 7,
            minute: 40,
            minutes: 39,
            metres: 6000,
          ),
          _penActivity(name: 'Walking', hour: 18, minute: 30, minutes: 24),
        ],
      )
      ..initialDayKey = savedKey;

/// 14: the calendar sheet over the first of December.
TodayFixture penCalendarSheet() {
  const sheetDayKey = '2026-12-01';
  return _penFixture(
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
      stressHours: _penStressCalm,
      kcal: 2480,
      battery: 84,
      steps: 11240,
      todayLoad: 12.4,
      note: 'you today',
      sleep: _penSleep(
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
        _penActivity(
          name: 'Running',
          hour: 7,
          minute: 10,
          minutes: 42,
          metres: 6100,
        ),
        _penActivity(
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
TodayFixture penBluetoothOff() => penGoodMorning()..bluetoothPrompt = true;

/// 16: the vitals card is still waiting on its own request.
TodayFixture penBodyLoading() =>
    penGoodMorning()..bodyCompleter = Completer<YourNormal>();

/// 17: the vitals request failed on its own.
TodayFixture penBodyError() => penGoodMorning()..bodyFail = true;

/// The moments page at [now], with the cards the moment needs.
TodayFixture penMomentsFixture({
  required DateTime now,
  int readiness = 78,
  Verdict verdict = Verdict.push,
  int steps = 9210,
  int energyNow = 54,
  int recharged = 41,
  int drained = 26,
  bool recovered = false,
  DateTime? readyAt,
  int? hoursLeft,
  double load = 12.4,
  int hr = 56,
  List<ActivityMetric>? activities,
  List<ReadinessBand>? bands,
}) {
  return TodayFixture()
    ..now = now
    ..metric = ((key) {
      final offset =
          DateTime.parse(todayKey).difference(DateTime.parse(key)).inDays;
      final pattern = bands ?? _momentBands;
      final index = pattern.length - 1 - offset;
      return dayMetric(
        key,
        readiness: readiness,
        verdict: verdict,
        steps: steps,
        trainingLoad: load,
        band: index >= 0 && index < pattern.length
            ? pattern[index]
            : ReadinessBand.good,
      );
    })
    ..stepsDay = StepsDay(
      dayKey: todayKey,
      goal: 10000,
      hourly: _momentHourly(now, steps),
      asOfAt: now,
    )
    ..energy = EnergyDay(
      dayKey: todayKey,
      now: energyNow,
      recharged: recharged,
      drained: drained,
      rechargeSplit: const EnergyRechargeSplit(sleep: 31, calmRest: 10),
      drainSplit: const EnergyDrainSplit(movement: 18, stress: 3, awake: 1),
      workoutProjection: const EnergyWorkoutProjection(
        sportId: 'run',
        steps: 5000,
        workoutsCounted: 12,
      ),
      waking30: [
        for (var index = 0; index < 10; index++)
          EnergyWakingDay(
            dayKey: '2026-11-2$index',
            value: 58 + index % 6,
            classification: index < 6
                ? EnergyWakingBand.full
                : index < 7
                ? EnergyWakingBand.some
                : null,
          ),
      ],
    )
    ..recovery = RecoveryTime(
      dayKey: todayKey,
      hoursLeft: hoursLeft ?? 18,
      recovered: recovered,
      readyAt: readyAt,
    )
    ..heartRate = MetricDaySummary(
      dayKey: todayKey,
      value: hr.toDouble(),
      average: 62,
      points: 1200,
      latestAt: istAt(13, 10),
      chart: const [
        TrendChartPoint(x: 0, value: 56),
        TrendChartPoint(x: 1, value: 56),
        TrendChartPoint(x: 2, value: 56),
        TrendChartPoint(x: 3, value: 57),
        TrendChartPoint(x: 4, value: 57),
        TrendChartPoint(x: 5, value: 56),
        TrendChartPoint(x: 6, value: 56),
        TrendChartPoint(x: 7, value: 56),
        TrendChartPoint(x: 8, value: 55),
        TrendChartPoint(x: 9, value: 56),
        TrendChartPoint(x: 10, value: 56),
        TrendChartPoint(x: 11, value: 56),
        TrendChartPoint(x: 12, value: 57),
        TrendChartPoint(x: 13, value: 56),
        TrendChartPoint(x: 14, value: 56),
        TrendChartPoint(x: 15, value: 56),
        TrendChartPoint(x: 16, value: 56),
        TrendChartPoint(x: 17, value: 56),
      ],
    )
    ..activities = activities ?? _momentActivities()
    ..recent = [
      for (var index = 0; index < 12; index++)
        ActivityMetric(
          kind: ActivityKind.workout,
          dayKey: dayKeyFor(istAt(17, 45, day: 30 - index * 2)),
          startedAt: istAt(17, 45, day: 30 - index * 2),
          endedAt: istAt(18, 30, day: 30 - index * 2),
          durationSec: 2700,
          sportType: 2,
          sportName: 'Run',
          hasDetail: true,
          distanceM: 6100,
        ),
    ]
    ..notes = const DayNotes(
      dayKey: todayKey,
      notes: {
        'today.moments.waking': 'good morning',
        'today.moments.midday': 'plenty left',
        'today.moments.workout': 'good time for it',
        'today.moments.after': 'settling',
        'today.moments.evening': 'full day',
        'today.moments.night': 'lights out soon',
        'today.check-in': 'good morning',
      },
    );
}

const List<ReadinessBand> _momentBands = [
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
  ReadinessBand.good,
];

/// The pen day's walks and runs, with the names the frames write.
List<ActivityMetric> _momentActivities() => [
  ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(7, 10),
    endedAt: istAt(7, 52),
    durationSec: 2520,
    sportType: 2,
    sportName: 'Run',
    hasDetail: true,
    distanceM: 6100,
    maxHr: 162,
  ),
  ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: todayKey,
    startedAt: istAt(18, 5),
    endedAt: istAt(18, 40),
    durationSec: 2100,
    sportType: 1,
    sportName: 'Walk',
    hasDetail: true,
    distanceM: 1200,
    maxHr: 128,
  ),
];

/// A day of steps that peaks in the morning and climbs again after lunch.
List<int> _momentHourly(DateTime now, int total) {
  final hour = istWallClock(now).hour;
  return [
    for (var index = 0; index < 24; index++)
      if (index <= hour && index >= 6)
        600 + (index % 4) * 450
      else if (index > hour && index <= 19)
        0
      else
        0,
  ];
}
