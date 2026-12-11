import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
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

const String today = '2026-11-30';
const String yesterday = '2026-11-29';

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
  String dayKey = today,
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
  dayKey: today,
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
  dayKey: today,
  baseline: const YourNormalBaseline(nights: 30, of: 30),
  signals: [YourNormalSignal(id: 'hrv', today: 52, low: low, high: high)],
);

/// Readings at 23:01, 23:05 and 23:06, plus one before the night and one
/// stress sample that the page must ignore.
List<HealthSample> samples() => [
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: today,
    sampledAt: istAt(22, 30, day: 29),
    value: 99,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: today,
    sampledAt: istAt(23, 1, day: 29),
    value: 40,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: today,
    sampledAt: istAt(23, 5, day: 29),
    value: 50,
  ),
  HealthSample(
    metric: HealthSeries.hrv,
    dayKey: today,
    sampledAt: istAt(23, 6, day: 29),
    value: 60,
  ),
  HealthSample(
    metric: HealthSeries.stress,
    dayKey: today,
    sampledAt: istAt(23, 6, day: 29),
    value: 30,
  ),
];

class MockMetrics extends Mock implements DailyMetricsService {}

class MockSeries extends Mock implements MetricSeriesService {}

class MockSleep extends Mock implements SleepService {}

class MockNormal extends Mock implements YourNormalService {}

class MockNotes extends Mock implements NotesService {}

class MockTrends extends Mock implements TrendsService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class Fixture {
  Fixture();

  DayMetric? Function(String dayKey) metric = (_) => dayMetric();
  SleepDay? sleep = night();
  YourNormal normal = usual();
  DayNotes notes = const DayNotes(
    dayKey: today,
    notes: {HrvDetailController.noteSlot: 'steady all night'},
  );
  List<HealthSample> series = samples();
  MetricTrendSummary trend = const MetricTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: today,
    average: 51,
  );
  RecoveryDaySummary recovery = const RecoveryDaySummary(
    dayKey: today,
    contributors: {'hrv': RecoveryContributor(value: 52, delta: 2)},
  );
  List<DayMetric>? stripDays;
  DateTime? lastSavedAt;
  bool notesFail = false;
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

  HrvDetailController put({String dayKey = today}) {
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
    when(() => normalService.fetchDay(any())).thenAnswer((_) async => normal);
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

void main() {
  setUpAll(() {
    registerFallbackValue(TrendPeriod.week);
  });

  group('page states', () {
    test('loading before the first read finishes', () async {
      final fixture = Fixture()..dayCompleter = Completer<DayMetric?>();
      final controller = fixture.put();
      final load = controller.load();
      expect(controller.pageState, HrvDetailPageState.loading);
      fixture.dayCompleter!.complete(dayMetric());
      await load;
      expect(controller.pageState, HrvDetailPageState.loaded);
    });

    test('loaded when the day has a reading', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.loaded);
      expect(controller.hrvMs, 52);
    });

    test('failed when the day read fails', () async {
      final fixture = Fixture()..dayFails = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.failed);
    });

    test('failed when the Cloud API is not configured', () async {
      final fixture = Fixture()
        ..dayFails = true
        ..dayFailure = ApiFailureType.notConfigured;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.failed);
    });

    test('offline when the phone cannot reach the server', () async {
      final fixture = Fixture()..offline = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.offline);
      expect(controller.hrvMs, 52);
    });

    test('noReading when the day has no HRV reading', () async {
      final fixture = Fixture()..series = const [];
      fixture.metric = (_) => dayMetric(hrv: null);
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.noReading);
      expect(controller.heroBand, isNull);
    });

    test('a failed strip read keeps the loaded page', () async {
      final fixture = Fixture()..stripFail = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.loaded);
      expect(controller.stripBands, everyElement(isNull));
    });
  });

  group('night ranges', () {
    test(
      'the hero, normal range, 7-night average and delta are served',
      () async {
        final controller = Fixture().put();
        await controller.load();
        expect(controller.hrvMs, 52);
        expect(controller.normalLow, 44);
        expect(controller.normalHigh, 60);
        expect(controller.sevenNightAvg, 51);
        expect(controller.vsNormal, 2);
      },
    );

    test('related rows read the same day and stay null when absent', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.restingHr, 54);
      expect(controller.recoveryScore, 78);
      expect(controller.sleepScore, 86);

      final empty = Fixture()
        ..metric = (_) =>
            dayMetric(restingHr: null, readiness: null, sleepScore: null);
      final second = empty.put();
      await second.load();
      expect(second.restingHr, isNull);
      expect(second.recoveryScore, isNull);
      expect(second.sleepScore, isNull);
    });

    test('the note reads the Related rows slot', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.note, 'steady all night');
    });

    test(
      'a failed note read keeps the page and leaves the note null',
      () async {
        final fixture = Fixture()..notesFail = true;
        final controller = fixture.put();
        await controller.load();
        expect(controller.note, isNull);
        expect(controller.pageState, HrvDetailPageState.loaded);
      },
    );

    test('savedHoursAgo counts whole hours since the saved stamp', () async {
      final fixture = Fixture()
        ..lastSavedAt = fixedNow().subtract(
          const Duration(hours: 2, minutes: 10),
        );
      final controller = fixture.put();
      await controller.load();
      expect(controller.savedHoursAgo, 2);

      final noStamp = Fixture().put();
      await noStamp.load();
      expect(noStamp.savedHoursAgo, isNull);
    });

    test('the chart keeps the night\'s HRV readings only', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.chart.map((point) => point.value), [40, 50, 60]);
      expect(controller.chartFrom, istAt(23, 0, day: 29));
      expect(controller.chartTo, istAt(23, 10, day: 29));
    });
  });

  group('band rule', () {
    test('a value exactly on a range edge is normal', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.bandFor(44), HrvBand.normal);
      expect(controller.bandFor(60), HrvBand.normal);
    });

    test('below the range is low and above it is high', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.bandFor(43.9), HrvBand.low);
      expect(controller.bandFor(60.1), HrvBand.above);
    });

    test('no value or no usual range has no band', () async {
      final fixture = Fixture()..normal = usual(low: null, high: null);
      final controller = fixture.put();
      await controller.load();
      expect(controller.bandFor(52), isNull);
      expect(controller.bandFor(null), isNull);
    });
  });

  group('strip', () {
    test('seven days end on local today with their served bands', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.stripDayKeys, [
        '2026-11-24',
        '2026-11-25',
        '2026-11-26',
        '2026-11-27',
        '2026-11-28',
        '2026-11-29',
        '2026-11-30',
      ]);
      expect(controller.stripBands, [
        ReadinessBand.fair,
        ReadinessBand.good,
        ReadinessBand.low,
        ReadinessBand.fair,
        ReadinessBand.good,
        ReadinessBand.good,
        null,
      ]);
    });

    test('selecting a strip day reloads it and keeps the strip', () async {
      final fixture = Fixture();
      final controller = fixture.put();
      await controller.load();
      await controller.selectDay('2026-11-27');
      expect(controller.selectedDayKey.value, '2026-11-27');
      verify(() => fixture.metrics.fetchDay('2026-11-27')).called(1);
      expect(controller.stripDayKeys.last, today);
    });

    test('a future or invalid day is ignored', () async {
      final fixture = Fixture();
      final controller = fixture.put();
      await controller.load();
      await controller.selectDay('2026-12-01');
      await controller.selectDay('nope');
      expect(controller.selectedDayKey.value, today);
      verify(() => fixture.metrics.fetchDay(today)).called(1);
    });
  });

  group('scrub', () {
    test('startScrub reads the bucket under the instant', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(0.55);
      expect(controller.scrubbing, isTrue);
      expect(controller.scrubValue, 55);
      expect(controller.scrubAt, istAt(23, 6, day: 29));
      expect(controller.scrubBand, HrvBand.normal);
    });

    test('moveScrub follows the finger to another bucket', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.moveScrub(0.1);
      expect(controller.scrubValue, 40);
      controller.moveScrub(0.55);
      expect(controller.scrubValue, 55);
    });

    test('past the last reading clamps to it', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(1);
      expect(controller.scrubAtEnd.value, isTrue);
      expect(controller.scrubValue, 60);
      expect(controller.scrubAt, istAt(23, 6, day: 29));
      expect(controller.scrubBucket, isNull);
    });

    test('endScrub returns the hero to the day reading', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(0.55);
      expect(controller.readingValue, 55);
      controller.endScrub();
      expect(controller.scrubbing, isFalse);
      expect(controller.readingValue, 52);
    });

    test('a night without samples has nothing to scrub', () async {
      final fixture = Fixture()..series = const [];
      final controller = fixture.put();
      await controller.load();
      controller.startScrub(0.5);
      expect(controller.scrubbing, isFalse);
      expect(controller.scrubValue, isNull);
    });
  });
}
