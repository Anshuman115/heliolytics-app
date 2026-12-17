import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';

const String todayKey = '2026-11-30';
const String yesterdayKey = '2026-11-29';

/// 10:00 on Monday 30 November 2026, IST.
DateTime fixedNow() => DateTime.utc(2026, 11, 30, 4, 30);

DateTime istAt(int hour, int minute, {int day = 30, int month = 11}) =>
    DateTime.utc(
      2026,
      month,
      day,
      hour,
      minute,
    ).subtract(const Duration(hours: 5, minutes: 30));

DayMetric dayMetric({
  String dayKey = todayKey,
  double? hrv = 52,
  double? restingHr = 54,
  int? readiness = 78,
  int? sleepScore = 86,
  ReadinessBand? band = ReadinessBand.good,
}) => DayMetric(
  dayKey: dayKey,
  hrvRmssd: hrv,
  restingHr: restingHr,
  readiness: readiness,
  readinessBand: band,
  sleepScore: sleepScore,
);

SleepDay night() => SleepDay(
  dayKey: todayKey,
  main: SleepSession(
    startedAt: istAt(23, 0, day: 29),
    endedAt: istAt(23, 10, day: 29),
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

YourNormal usual({double? low = 44, double? high = 60}) => YourNormal(
  dayKey: todayKey,
  baseline: const YourNormalBaseline(nights: 30, of: 30),
  signals: [YourNormalSignal(id: 'hrv', today: 52, low: low, high: high)],
);

/// Readings at 23:01, 23:05 and 23:06, plus one before the night and one
/// stress sample that the page must ignore.
List<HealthSample> samples() => [
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: todayKey,
    sampledAt: istAt(22, 30, day: 29),
    value: 99,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: todayKey,
    sampledAt: istAt(23, 1, day: 29),
    value: 40,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: todayKey,
    sampledAt: istAt(23, 5, day: 29),
    value: 50,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: todayKey,
    sampledAt: istAt(23, 6, day: 29),
    value: 60,
  ),
  HealthSample(
    metric: HealthSeries.stress,
    dayKey: todayKey,
    sampledAt: istAt(23, 6, day: 29),
    value: 30,
  ),
];

/// GetX starts and deletes what it holds by calling these two callbacks.
mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockMetrics extends Mock
    with _ServiceLifecycle
    implements DailyMetricsService {}

class MockSeries extends Mock
    with _ServiceLifecycle
    implements MetricSeriesService {}

class MockSleep extends Mock with _ServiceLifecycle implements SleepService {}

class MockNormal extends Mock
    with _ServiceLifecycle
    implements YourNormalService {}

class MockNotes extends Mock with _ServiceLifecycle implements NotesService {}

class MockTrends extends Mock with _ServiceLifecycle implements TrendsService {}

class MockAuth extends Mock with _ServiceLifecycle implements AuthKeyStorage {}

class Fixture {
  Fixture();

  DayMetric? Function(String dayKey) metric = (_) => dayMetric();
  SleepDay? sleep = night();

  /// The night session the page draws its axis from.
  void useNight({required DateTime startedAt, required DateTime endedAt}) {
    sleep = SleepDay(
      dayKey: todayKey,
      main: SleepSession(
        startedAt: startedAt,
        endedAt: endedAt,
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
  }
  YourNormal normal = usual();
  DayNotes notes = const DayNotes(
    dayKey: todayKey,
    notes: {HrvDetailController.noteSlot: 'steady all night'},
  );
  List<HealthSample> series = samples();
  MetricTrendSummary trend = const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: todayKey,
    average: 51,
  );
  RecoveryDaySummary recovery = const RecoveryDaySummary(
    dayKey: todayKey,
    contributors: {'hrv': RecoveryContributor(value: 52, delta: 2)},
  );
  List<DayMetric>? stripDays;
  DateTime? lastSavedAt;
  bool notesFail = false;
  bool normalUnserved = false;
  bool stripFail = false;
  Completer<DayMetric?>? dayCompleter;
  ApiFailureType dayFailure = ApiFailureType.serverError;
  bool dayFails = false;
  bool offline = false;

  final MockMetrics metrics = MockMetrics();
  final MockSeries seriesService = MockSeries();
  final MockSleep sleepService = MockSleep();
  final MockNormal normalService = MockNormal();
  final MockNotes notesService = MockNotes();
  final MockTrends trends = MockTrends();
  final MockAuth auth = MockAuth();
  final ConnectivityState connectivity = ConnectivityState();

  HrvDetailController put({String dayKey = todayKey}) {
    registerFallbackValue(TrendPeriod.week);
    when(() => metrics.fetchDay(any())).thenAnswer((invocation) {
      if (dayCompleter != null) return dayCompleter!.future;
      if (dayFails) {
        return Future<DayMetric?>.error(
          ApiException(type: dayFailure, path: '/api/daily-metrics'),
        );
      }
      return Future.value(
        metric(invocation.positionalArguments.first as String),
      );
    });
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) {
      if (stripFail) {
        return Future<List<DayMetric>>.error(
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/daily-metrics',
          ),
        );
      }
      return Future.value(stripDays ?? _stripDays());
    });
    when(() => normalService.fetchDay(any())).thenAnswer((_) async {
      if (normalUnserved) {
        throw const ApiException(
          type: ApiFailureType.notFound,
          path: '/api/your-normal',
          code: ApiException.unservedRouteCode,
          message: 'no such route',
        );
      }
      return normal;
    });
    when(() => notesService.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return notes;
    });
    when(
      () => trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((_) async => trend);
    when(() => trends.recoveryDay(any())).thenAnswer((_) async => recovery);
    when(
      () => seriesService.fetchSeriesForDay(any()),
    ).thenAnswer((_) async => series);
    when(() => sleepService.fetchDay(any())).thenAnswer((_) async => sleep);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => lastSavedAt);
    connectivity.offline.value = offline;
    return HrvDetailController(
      dayKey: dayKey,
      metrics: metrics,
      series: seriesService,
      sleep: sleepService,
      normal: normalService,
      notes: notesService,
      trends: trends,
      auth: auth,
      connectivity: connectivity,
      now: fixedNow,
    );
  }

  List<DayMetric> _stripDays() {
    const bands = [
      ReadinessBand.fair,
      ReadinessBand.good,
      ReadinessBand.low,
      ReadinessBand.fair,
      ReadinessBand.good,
      ReadinessBand.good,
      null,
    ];
    const keys = [
      '2026-11-24',
      '2026-11-25',
      '2026-11-26',
      '2026-11-27',
      '2026-11-28',
      '2026-11-29',
      '2026-11-30',
    ];
    return [
      for (var i = 0; i < keys.length; i++)
        dayMetric(dayKey: keys[i], band: bands[i]),
    ];
  }
}

