import 'dart:async';

import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';

const String todayKey = '2026-11-30';
const String yesterdayKey = '2026-11-29';
const String savedKey = '2026-11-28';

/// 10:00 on Monday 30 November 2026, IST.
DateTime fixedNow() => DateTime.utc(2026, 11, 30, 4, 30);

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
    sleepMins: 466,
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
  ),
];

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

class MockMetrics extends Mock implements DailyMetricsService {}

class MockSleep extends Mock implements SleepService {}

class MockActivities extends Mock implements ActivitiesService {}

class MockNormal extends Mock implements YourNormalService {}

class MockNotes extends Mock implements NotesService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockBand extends Mock implements BandSessionService {}

class MockSync extends Mock implements SyncOrchestratorService {}

class MockCache extends Mock implements DailyBundleCacheStorage {}

class MockConfig extends Mock implements ApiConfigStorage {}

/// Stubs every service Today reads and builds the controller over them.
class TodayFixture {
  TodayFixture();

  DayMetric Function(String dayKey) metric = defaultDayMetric;
  SleepDay? sleep = defaultSleep();
  List<ActivityMetric> activities = defaultActivities();
  YourNormal? normal = defaultNormal();
  DayNotes? notes = defaultNotes();

  bool apiMissing = false;
  bool pending = false;
  int battery = 84;
  bool failing = false;
  bool notesFail = false;
  bool bodyFail = false;
  Completer<YourNormal>? bodyCompleter;

  String? newestSaved;
  DateTime? lastSyncedAt;
  BandRadioState? bluetooth = BandRadioState.ready;
  DayBundle? cachedBundle;
  StreamController<BandRadioState>? radio;

  final MockMetrics metrics = MockMetrics();
  final MockSleep sleepService = MockSleep();
  final MockActivities activitiesService = MockActivities();
  final MockNormal normalService = MockNormal();
  final MockNotes notesService = MockNotes();
  final MockAuth auth = MockAuth();
  final MockBand band = MockBand();
  final MockSync sync = MockSync();
  final MockCache cache = MockCache();
  final MockConfig config = MockConfig();

  TodayController? _controller;

  DateTime get _now => fixedNow();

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
    when(() => auth.readBattery()).thenAnswer((_) async => battery);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async {
      return lastSyncedAt ?? _now;
    });
    when(() => cache.newestDayKey()).thenAnswer((_) async => newestSaved);
    when(() => cache.read(any())).thenAnswer(
      (invocation) async => invocation.positionalArguments.first == savedKey
          ? cachedBundle
          : null,
    );
    when(() => cache.write(any(), any())).thenAnswer((_) async {});
    when(() => config.isConfigured()).thenAnswer((_) async => !apiMissing);
    when(() => band.bluetoothState()).thenAnswer((_) async => bluetooth!);
    when(
      () => band.bluetoothChanges,
    ).thenAnswer((_) => radio?.stream ?? const Stream<BandRadioState>.empty());
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    final controller = TodayController(
      metrics: metrics,
      sleep: sleepService,
      activities: activitiesService,
      normal: normalService,
      notes: notesService,
      auth: auth,
      band: band,
      sync: sync,
      cache: cache,
      config: config,
      initialDayKey: todayKey,
      now: () => _now,
    );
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

int _penDaysAfterStart(String dayKey) => dayKeyToDate(
  dayKey,
).difference(dayKeyToDate(shiftDayKey(todayKey, -29))).inDays;

ReadinessBand _penBandFor(String dayKey) {
  final index = _penDaysAfterStart(dayKey) - 1;
  if (index < 0 || index >= _penBands.length) return ReadinessBand.fair;
  return _penBands[index];
}

/// The training load that draws [heights] at 1.6 px per unit.
List<double> _penLoads(List<double> heights) => [
  for (final height in heights) height / 1.6,
];

SleepDay _penSleep({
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
}) => SleepDay(
  dayKey: todayKey,
  main: SleepSession(
    startedAt: _ist(startDay, startHour, startMinute),
    endedAt: _ist(30, endHour, endMinute),
    score: score,
    totalMins: total,
    deepMins: deep,
    remMins: rem,
    lightMins: light,
    wakeMins: wake,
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

TodayFixture _penFixture({
  required int readiness,
  required Verdict verdict,
  required double hrv,
  required double rhr,
  required double temp,
  required double breath,
  required int spo2,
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
}) {
  final loads = _penLoads(loadHeights);
  final fixture = TodayFixture()
    ..battery = battery
    ..sleep = sleep
    ..activities = activities
    ..notes = DayNotes(
      dayKey: todayKey,
      notes: {TodayController.noteSlot: note},
    );
  if (normal != null) fixture.normal = normal;
  fixture.metric = (key) {
    final offset = _penDaysAfterStart(key) - (29 - 6);
    final load = offset >= 0 && offset < loads.length ? loads[offset] : 0.0;
    return dayMetric(
      key,
      readiness: key == todayKey ? readiness : 70,
      band: _penBandFor(key),
      verdict: key == todayKey ? verdict : null,
      hrv: key == todayKey ? hrv : 52,
      restingHr: key == todayKey ? rhr : 54,
      temp: key == todayKey ? temp : 0.1,
      breath: key == todayKey ? breath : 14.2,
      spo2: (key == todayKey ? spo2 : 97).toDouble(),
      trainingLoad: key == todayKey ? todayLoad ?? loads.last : load,
      stressAvg: key == todayKey ? stress : 30,
      steps: key == todayKey ? steps : 9000,
      dayCaloriesKcal: key == todayKey ? kcal : 2000,
    );
  };
  return fixture;
}

TodayFixture penGoodMorning() => _penFixture(
  readiness: 84,
  verdict: Verdict.push,
  hrv: 52,
  rhr: 54,
  temp: 0.1,
  breath: 14.2,
  spo2: 97,
  loadHeights: const [7, 11, 4, 15, 10, 20, 13],
  stress: 32,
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
