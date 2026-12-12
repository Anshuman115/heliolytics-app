import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/bindings/compare_binding.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

/// The lifecycle callbacks GetX needs when a mocked service is put.
mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockMetricSeries extends Mock
    with _ServiceLifecycle
    implements MetricSeriesService {}

class _MockDaily extends Mock
    with _ServiceLifecycle
    implements DailyMetricsService {}

class _MockEnergy extends Mock
    with _ServiceLifecycle
    implements EnergyService {}

class _MockHealth extends Mock
    with _ServiceLifecycle
    implements HealthMetricsService {}

class _MockNotes extends Mock with _ServiceLifecycle implements NotesService {}

({_MockMetricSeries metricSeries, _MockNotes notes}) _register() {
  final metricSeries = _MockMetricSeries();
  final daily = _MockDaily();
  final energy = _MockEnergy();
  final health = _MockHealth();
  final notes = _MockNotes();
  when(
    () => metricSeries.fetchCompare(
      metricA: any(named: 'metricA'),
      metricB: any(named: 'metricB'),
      range: any(named: 'range'),
    ),
  ).thenAnswer((invocation) async {
    final first = invocation.namedArguments[#metricA] as String;
    final second = invocation.namedArguments[#metricB] as String;
    final range = invocation.namedArguments[#range] as CompareRange;
    return CompareSeries(
      range: range.wire,
      metrics: [first, second],
      sharedDays: 30,
      movedTogetherDays: 23,
      link: CompareLink.strong,
    );
  });
  when(() => daily.fetchDay(any())).thenAnswer((_) async => comparePickerDay());
  when(
    () => energy.fetchDay(any()),
  ).thenAnswer((_) async => const EnergyDay(dayKey: healthDayKey, now: 62));
  when(() => health.fetchRegularity(any())).thenAnswer(
    (_) async => const RegularityDay(dayKey: healthDayKey, index: 84),
  );
  when(() => notes.fetchDay(any())).thenAnswer(
    (_) async => healthNotes(
      'often move together',
      slot: CompareController.overlaidSlot,
    ),
  );
  Get.put<MetricSeriesService>(metricSeries);
  Get.put<DailyMetricsService>(daily);
  Get.put<EnergyService>(energy);
  Get.put<HealthMetricsService>(health);
  Get.put<NotesService>(notes);
  Get.put<ConnectivityState>(ConnectivityState());
  return (metricSeries: metricSeries, notes: notes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => registerFallbackValue(CompareRange.month));
  tearDown(resetGetx);

  test('the binding ignores the carried day and reads today', () async {
    final services = _register();
    Get.parameters = {
      Routes.dayKeyParam: '2026-11-30',
      Routes.compareMetricParam: 'bogus',
    };

    CompareBinding().dependencies();
    final controller = Get.find<CompareController>();
    await Future<void>.delayed(Duration.zero);

    expect(controller.metricA.value, CompareController.defaultMetricA);
    expect(controller.metricB.value, CompareController.defaultMetricB);
    expect(controller.dayKey.value, todayDayKey());
    expect(controller.axisDays.last, todayDayKey());
    verify(() => services.notes.fetchDay(todayDayKey())).called(1);
  });

  test('the binding still accepts a supported first metric', () async {
    final services = _register();
    Get.parameters = {Routes.compareMetricParam: 'steps'};

    CompareBinding().dependencies();
    final controller = Get.find<CompareController>();
    await Future<void>.delayed(Duration.zero);

    expect(controller.metricA.value, 'steps');
    expect(controller.metricB.value, 'sleepScore');
    verify(
      () => services.metricSeries.fetchCompare(
        metricA: 'steps',
        metricB: 'sleepScore',
        range: CompareRange.month,
      ),
    ).called(1);
  });
}
