import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';

class _MockTrends extends Mock implements TrendsService {}

class _MockNotes extends Mock implements NotesService {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockSync extends Mock implements SyncOrchestratorService {}

const String _dayKey = '2026-11-30';

StressDaySummary _summary({
  required int whole,
  required int sleep,
  double? average = 32,
  double? latestValue,
}) {
  final samples = [
    for (var index = 0; index < whole; index++)
      HealthSample(
        metric: HealthSeries.stress,
        dayKey: _dayKey,
        sampledAt: DateTime.utc(2026, 11, 30, 10, index),
        value: index < sleep ? 30 : 50,
      ),
  ];
  return StressDaySummary(
    dayKey: _dayKey,
    average: average,
    latestValue: latestValue,
    latestAt: samples.isEmpty ? null : samples.last.sampledAt,
    wholeDay: StressZoneBreakdown.fromSamples(samples),
    duringSleep: StressZoneBreakdown.fromSamples(samples.take(sleep).toList()),
  );
}

class _MockNav extends Mock implements ShellNavController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

void main() {
  late _MockTrends trends;
  late _MockNotes notes;
  late _MockAuth auth;
  late _MockSync sync;

  setUp(() {
    trends = _MockTrends();
    notes = _MockNotes();
    auth = _MockAuth();
    sync = _MockSync();
    when(() => notes.fetchDay(_dayKey)).thenAnswer(
      (_) async => const DayNotes(dayKey: _dayKey),
    );
    when(() => auth.readBattery()).thenAnswer((_) async => 84);
  });

  StressController newController() => StressController(
    dayKey: _dayKey,
    trends: trends,
    notes: notes,
    auth: auth,
    sync: sync,
  );

  test('starts in loading before the fetch finishes', () {
    expect(newController().pageState, StressPageState.loading);
  });

  test('no readings and no served average is noData', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 0, sleep: 0, average: null));
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, StressPageState.noData);
  });

  test('one reading of the day is oneSample', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 1, sleep: 1));
    final controller = newController();

    await controller.load();

    expect(controller.pageState, StressPageState.oneSample);
  });

  test('readings outside sleep are noSleepStress', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 0));
    final controller = newController();

    await controller.load();

    expect(controller.pageState, StressPageState.noSleepStress);
  });

  test('readings in sleep are loaded', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1));
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, StressPageState.loaded);
  });

  test('another API failure maps to error and keeps the battery', () async {
    when(() => trends.stressDay(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/metrics/series',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.failed);
    expect(controller.pageState, StressPageState.error);
    expect(controller.batteryPercent.value, 84);
    verifyInOrder([() => auth.readBattery(), () => trends.stressDay(_dayKey)]);
  });

  test('syncNow connects first and then reloads the day', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1));
    when(() => sync.manualSync()).thenAnswer((_) async => const SyncNothingNew());
    final controller = newController();
    await controller.load();
    clearInteractions(trends);

    await controller.syncNow();

    verifyInOrder([() => sync.manualSync(), () => trends.stressDay(_dayKey)]);
    expect(controller.pageState, StressPageState.loaded);
  });

  test('fetches the day notes and reads the stress slot', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1, latestValue: 85));
    when(() => notes.fetchDay(_dayKey)).thenAnswer(
      (_) async => const DayNotes(
        dayKey: _dayKey,
        notes: {'day-details.stress': 'ease off'},
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.note, 'ease off');
    expect(controller.dayNotes.value?.dayKey, _dayKey);
    verify(() => notes.fetchDay(_dayKey)).called(1);
  });

  test('a failed notes fetch leaves the note null and the screen loads', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1));
    when(() => notes.fetchDay(_dayKey)).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/notes',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.note, isNull);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, StressPageState.loaded);
  });

  test('wholeDayHours rounds the whole-day minutes', () async {
    when(() => trends.stressDay(_dayKey)).thenAnswer(
      (_) async => const StressDaySummary(
        dayKey: _dayKey,
        average: 32,
        wholeDay: StressZoneBreakdown(
          minutes: {StressZone.low: 322},
          percent: {StressZone.low: 100},
        ),
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.wholeDayHours, 5);
  });

  test('latestZone is low at 32 and high at 85', () async {
    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1, latestValue: 32));
    final low = newController();
    await low.load();

    expect(low.latestValue, 32);
    expect(low.latestZone, StressZone.low);

    when(
      () => trends.stressDay(_dayKey),
    ).thenAnswer((_) async => _summary(whole: 2, sleep: 1, latestValue: 85));
    final high = newController();
    await high.load();

    expect(high.latestValue, 85);
    expect(high.latestZone, StressZone.high);
  });

  test('See trends keeps the day on screen', () {
    final nav = _MockNav();
    when(
      () => nav.open(
        NavTab.trends,
        metric: 'stress',
        dayKey: _dayKey,
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(nav);
    addTearDown(Get.reset);

    newController().openTrends();

    verify(
      () => nav.open(NavTab.trends, metric: 'stress', dayKey: _dayKey),
    ).called(1);
  });
}
