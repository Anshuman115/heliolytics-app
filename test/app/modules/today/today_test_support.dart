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
  int? dayCaloriesKcal = 2480,
  int? workoutCalories = 900,
  double? stressAvg = 32,
}) {
  return DayMetric(
    dayKey: dayKey,
    steps: 11240,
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
    when(() => auth.readBattery()).thenAnswer((_) async => 84);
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
