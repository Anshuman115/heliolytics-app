import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';

import '../../../support/memory_settings.dart';
import '../today_test_support.dart';
import '../../../support/test_server.dart';

const String _baseUrl = 'https://example.test';

class MockAuth extends Mock implements AuthKeyStorage {}

class MockBand extends Mock implements BandSessionService {}

class MockSync extends Mock implements SyncOrchestratorService {}

class MockRecorder extends Mock implements WorkoutRecorderService {}

class MockReminder extends Mock implements WindDownReminderStorage {}

/// One GET as the app sent it: route plus the exact query.
typedef _Read = ({String path, String query});

/// A Dio adapter that answers every read and records the requests. The
/// fixture test asserts how many GETs Today caused, per route and parameters.
class _CountingAdapter implements HttpClientAdapter {
  _CountingAdapter(this.steps);

  /// The steps the day's daily-metrics row serves. A test moves it to prove
  /// the first read after an accepted ingest asks the server again.
  final int Function() steps;
  final List<_Read> reads = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    reads.add((path: uri.path, query: uri.query));
    final body = jsonEncode(_reply(uri));
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  Map<String, dynamic> _reply(Uri uri) {
    final query = uri.queryParameters;
    switch (uri.path) {
      case DailyMetricsService.path:
        final from = query['from']!;
        final to = query['to']!;
        return {
          'days': [
            for (final key in _daysBetween(from, to))
              {'dayKey': key, 'stressAvg': 32, 'steps': steps()},
          ],
        };
      case SleepService.planPath:
        return {'sleepNeedMin': 480, 'wakeWeekday': '06:30'};
      case SleepService.deletedPath:
        return {'count': 0, 'items': <dynamic>[]};
      case '/api/sleep':
        final day = query['from']!;
        return {
          'days': [
            {
              'dayKey': day,
              'main': {
                'startedAt': '2026-11-29T17:28:00Z',
                'endedAt': '2026-11-30T01:14:00Z',
                'score': 86,
                'totalMins': 466,
                'deepMins': 90,
                'remMins': 110,
                'lightMins': 264,
                'wakeMins': 2,
                'stages': <dynamic>[],
              },
              'naps': <dynamic>[],
            },
          ],
        };
      case '/api/activities':
        return {'activities': <dynamic>[]};
      case NotesService.path:
        return {'dayKey': query['date'], 'notes': <String, dynamic>{}};
      case YourNormalService.path:
        return {
          'dayKey': query['date'],
          'baseline': {'nights': 30, 'of': 30},
          'signals': <dynamic>[],
        };
      case StepsService.path:
        return {'dayKey': query['date'], 'hourly': <dynamic>[]};
      case WeekSummaryService.path:
        return {'weekStart': query['weekStart'], 'days': <dynamic>[]};
      case WearSegmentsService.path:
        return {'dayKey': query['date']};
      case '/api/metrics/series':
        return {'days': <dynamic>[]};
      default:
        return <String, dynamic>{};
    }
  }

  static Iterable<String> _daysBetween(String from, String to) sync* {
    var date = dayKeyToDate(from);
    final end = dayKeyToDate(to);
    while (!date.isAfter(end)) {
      yield dayKeyFor(date);
      date = date.add(const Duration(days: 1));
    }
  }
}

/// Today over the real read services and one recording HTTP boundary.
class MockUserProfileStorage extends Mock implements UserProfileStorage {}

class _HttpTodayFixture {
  _HttpTodayFixture() {
    final adapter = _CountingAdapter(() => stepsValue);
    _adapter = adapter;
    final dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = adapter;
    final config = testServer(url: _baseUrl);
    metrics = DailyMetricsService(config, dio: dio);
    sleep = SleepService(config, dio: dio);
    activities = ActivitiesService(config, dio: dio);
    notes = NotesService(config, dio: dio);
    normal = YourNormalService(config, dio: dio);
    steps = StepsService(config, dio: dio);
    week = WeekSummaryService(config, dio: dio);
    wear = WearSegmentsService(config, dio: dio);
    trends = TrendsService(
      dailyMetrics: metrics,
      series: MetricSeriesService(config, dio: dio),
      sleep: sleep,
      activities: activities,
    );
    checkIns = CheckInsService(config, dio: dio);
    final phone = MockUserProfileStorage();
    when(() => phone.readOwed()).thenReturn(const {});
    profile = ProfileService(config, phone: phone, dio: dio);

    when(() => auth.readBattery()).thenAnswer((_) async => 84);
    when(() => sync.lastSyncDone).thenReturn(Rxn<DateTime>(fixedNow()));
    when(() => auth.hasKey()).thenAnswer((_) async => true);
    when(() => auth.hasMac()).thenAnswer((_) async => true);
    when(() => band.batteryStatus).thenReturn(Rxn<StrapBatteryStatus>(null));
    when(() => band.snapshot).thenReturn(Rx(const BandSessionSnapshot()));
    when(() => band.connectPhase).thenReturn(Rxn<BandConnectPhase?>(null));
    when(
      () => band.bluetoothChanges,
    ).thenAnswer((_) => const Stream<BandRadioState>.empty());
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    when(() => sync.run).thenReturn(Rx(const SyncRunSnapshot()));
    when(
      () => sync.manualSync(),
    ).thenAnswer((_) async => const SyncNothingNew());
    when(() => sync.cancelManualResume()).thenAnswer((_) {});
    when(() => recorder.recording).thenReturn(Rxn<WorkoutRecording?>(null));
    when(() => reminder.enabled).thenReturn(false.obs);
  }

  late final _CountingAdapter _adapter;
  late final DailyMetricsService metrics;
  late final SleepService sleep;
  late final ActivitiesService activities;
  late final NotesService notes;
  late final YourNormalService normal;
  late final StepsService steps;
  late final WeekSummaryService week;
  late final WearSegmentsService wear;
  late final TrendsService trends;
  late final CheckInsService checkIns;
  late final ProfileService profile;

  int stepsValue = 11240;

  final MockAuth auth = MockAuth();
  final MockBand band = MockBand();
  final MockSync sync = MockSync();
  final MockRecorder recorder = MockRecorder();
  final MockDetection detection = MockDetection();
  final MockReminder reminder = MockReminder();
  final ConnectivityState connectivity = ConnectivityState();

  TodayController create({String? initialDayKey}) => TodayController(
    metrics: metrics,
    sleep: sleep,
    activities: activities,
    cards: TodayCardsService(
      normal: normal,
      notes: notes,
      trends: trends,
      steps: steps,
      week: week,
      wear: wear,
    ),
    auth: auth,
    band: band,
    sync: sync,
    cache: DailyBundleCacheStorage(),
    connectivity: connectivity,
    reminder: reminder,
    layout: TodayLayoutStorage(testSettings),
    recorder: recorder,
    detection: detection,
    dayKey: TodayDayKeyService(now: fixedNow),
    profile: profile,
    checkIns: checkIns,
    initialDayKey: initialDayKey,
    now: fixedNow,
  );

  List<_Read> get reads => _adapter.reads;

  int count(String path, {String? query}) => reads
      .where(
        (read) => read.path == path && (query == null || read.query == query),
      )
      .length;

  int get totalGets => reads.length;

  String describe() {
    final grouped = <String, int>{};
    for (final read in reads) {
      final key = '${read.path}?${read.query}';
      grouped[key] = (grouped[key] ?? 0) + 1;
    }
    final entries = grouped.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return [
      'GETs: $totalGets',
      for (final entry in entries) '${entry.value} x ${entry.key}',
    ].join('\n');
  }
}

void main() {
  const today = '2026-11-30';
  const rangeStart = '2026-11-01';
  const yesterday = '2026-11-29';

  test('a cold Today open reads each equivalent route once', () async {
    final fixture = _HttpTodayFixture();
    final controller = fixture.create();
    addTearDown(controller.onClose);

    await controller.load();

    expect(
      fixture.count(DailyMetricsService.path, query: 'from=$today&to=$today'),
      1,
      reason: fixture.describe(),
    );
    expect(
      fixture.count(
        DailyMetricsService.path,
        query: 'from=$rangeStart&to=$today',
      ),
      1,
      reason: fixture.describe(),
    );
    expect(
      fixture.count('/api/sleep', query: 'from=$today&to=$today'),
      1,
      reason: fixture.describe(),
    );
    expect(
      fixture.count('/api/metrics/series', query: 'from=$today&to=$today'),
      1,
      reason: fixture.describe(),
    );
    expect(
      fixture.count(
        '/api/metrics/series',
        query: 'from=$yesterday&to=$yesterday',
      ),
      1,
      reason: fixture.describe(),
    );
    expect(fixture.totalGets, 12, reason: fixture.describe());
  });

  test('Today and a trend read share one history GET', () async {
    final fixture = _HttpTodayFixture();
    final controller = fixture.create();
    addTearDown(controller.onClose);

    // The month trend reads the same history the dots and baseline read; the
    // two windows must be one request, not 29 and 30 days.
    await Future.wait([
      controller.load(),
      fixture.trends.loadTrend(dayKey: today, period: TrendPeriod.month),
    ]);

    final history = fixture.reads.where(
      (read) =>
          read.path == DailyMetricsService.path &&
          read.query != 'from=$today&to=$today',
    );
    expect(history, hasLength(1), reason: fixture.describe());
    expect(
      history.single.query,
      'from=$rangeStart&to=$today',
      reason: fixture.describe(),
    );
  });

  test('a warm page and an unchanged sync issue no new reads', () async {
    final fixture = _HttpTodayFixture();
    final controller = fixture.create()..onInit();
    addTearDown(controller.onClose);
    await pumpEventQueue();
    final afterOpen = fixture.totalGets;
    expect(afterOpen, greaterThan(0), reason: fixture.describe());

    // Returning to the kept-alive tab and a run that found nothing new must
    // not read the day again.
    await pumpEventQueue();
    fixture.sync.run.value = const SyncRunSnapshot(outcome: SyncNothingNew());
    await pumpEventQueue();

    expect(fixture.totalGets, afterOpen, reason: fixture.describe());
  });

  test('a failed pull is not a reason to read the day again', () async {
    final fixture = _HttpTodayFixture();
    final controller = fixture.create();
    addTearDown(controller.onClose);
    await controller.load();
    final afterOpen = fixture.totalGets;
    when(
      () => fixture.sync.manualSync(),
    ).thenAnswer((_) async => const SyncFailed('Stopped'));

    await controller.pullToSync();

    expect(fixture.totalGets, afterOpen, reason: fixture.describe());
  });

  test('an accepted ingest reads the day once more', () async {
    final fixture = _HttpTodayFixture();
    final controller = fixture.create()..onInit();
    addTearDown(controller.onClose);
    await pumpEventQueue();
    final afterOpen = fixture.totalGets;
    expect(controller.day.value?.steps, 11240);

    fixture
      ..stepsValue = 20000
      ..sync.run.value = const SyncRunSnapshot(
        outcome: SyncAccepted(storedRows: 42),
      );
    await pumpEventQueue();

    expect(fixture.totalGets, afterOpen * 2, reason: fixture.describe());
    expect(controller.day.value?.steps, 20000);
  });
}
