import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/all_metrics_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/hr_detail.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/all_metrics/controllers/all_metrics_controller.dart';

const String allMetricsDayKey = '2026-11-30';

class MockAllMetricsService extends Mock implements AllMetricsService {}

class MockMetricSeries extends Mock implements MetricSeriesService {}

class MockAllMetricsNotes extends Mock implements NotesService {}

class MockAllMetricsAuth extends Mock implements AuthKeyStorage {}

/// The values the OpenPencil grouped-list frame draws.
AllMetricsDay openPencilAllMetricsDay() => const AllMetricsDay(
  dayKey: allMetricsDayKey,
  day: DayMetric(
    dayKey: allMetricsDayKey,
    steps: 11240,
    avgHr: 62,
    restingHr: 54,
    hrvRmssd: 52,
    respRate: 14.2,
    spo2Avg: 97,
    stressAvg: 32,
    skinTempDeviationC: 0.1,
    sleepScore: 86,
    dayCaloriesKcal: 2480,
    trainingLoad: 12.4,
    readiness: 78,
  ),
  energy: EnergyDay(dayKey: allMetricsDayKey, now: 64),
  recoveryTime: RecoveryTime(
    dayKey: allMetricsDayKey,
    hoursLeft: 9,
  ),
  vo2Max: Vo2MaxDay(dayKey: allMetricsDayKey, value: 46),
  regularity: RegularityDay(dayKey: allMetricsDayKey, index: 82),
  breathing: BreathingDay(dayKey: allMetricsDayKey, perHour: 3),
  heartPoints: HeartPointsDay(dayKey: allMetricsDayKey, points: 38),
  activeMinutes: ActiveMinutesDay(
    dayKey: allMetricsDayKey,
    moderate: 38,
    vigorous: 8,
  ),
  distance: DistanceDay(dayKey: allMetricsDayKey, totalM: 8400),
  floors: FloorsDay(dayKey: allMetricsDayKey, total: 12),
  onYourFeet: OnYourFeetDay(
    dayKey: allMetricsDayKey,
    totals: OnYourFeetTotals(onFeetMin: 580),
  ),
);

/// One screen's worth of stubbed reads, with the switches the OpenPencil states need.
class AllMetricsFixture {
  AllMetricsFixture();

  AllMetricsDay? day = openPencilAllMetricsDay();
  HrDetail hr = const HrDetail(latest: HrReading(bpm: 68));
  DayNotes? notes = const DayNotes(dayKey: allMetricsDayKey);
  DateTime? savedAt;
  bool offline = false;
  bool pending = false;
  bool failing = false;
  bool notesFail = false;
  String initialQuery = '';
  bool collapsedAll = false;

  final MockAllMetricsService service = MockAllMetricsService();
  final MockMetricSeries series = MockMetricSeries();
  final MockAllMetricsNotes notesService = MockAllMetricsNotes();
  final MockAllMetricsAuth auth = MockAllMetricsAuth();
  final ConnectivityState connectivity = ConnectivityState();

  AllMetricsController? _controller;

  AllMetricsController put() {
    when(() => service.fetchDay(any())).thenAnswer((_) async {
      if (pending) return Completer<AllMetricsDay>().future;
      if (failing) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        );
      }
      return day!;
    });
    when(() => series.fetchHrDetail(any())).thenAnswer((_) async {
      if (pending) return Completer<HrDetail>().future;
      if (failing) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/metrics/hr',
        );
      }
      return hr;
    });
    when(() => notesService.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return notes ?? const DayNotes(dayKey: allMetricsDayKey);
    });
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => savedAt);
    connectivity.offline.value = offline;

    final controller = AllMetricsController(
      dayKey: allMetricsDayKey,
      service: service,
      series: series,
      notes: notesService,
      auth: auth,
      connectivity: connectivity,
    );
    _controller = controller;
    if (initialQuery.isNotEmpty) controller.setQuery(initialQuery);
    if (collapsedAll) controller.collapsed.assignAll(AllMetricGroup.values);
    return controller;
  }

  /// Builds the controller and registers it for a view test.
  AllMetricsController register() {
    final controller = put();
    Get.put<AllMetricsController>(controller);
    return controller;
  }

  AllMetricsController get controller => _controller!;
}
