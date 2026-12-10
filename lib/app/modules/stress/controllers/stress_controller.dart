import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Stress page states Pen draws.
enum StressPageState {
  loading,
  error,
  noData,
  oneSample,
  noSleepStress,
  loaded,
}

/// Day details › Stress: the day's stress numbers and the half-hour chart.
class StressController extends GetxController {
  StressController({
    required this.dayKey,
    required TrendsService trends,
    required AuthKeyStorage auth,
    required SyncOrchestratorService sync,
  }) : _trends = trends,
       _auth = auth,
       _sync = sync;

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The day this page shows.
  final String dayKey;

  final TrendsService _trends;
  final AuthKeyStorage _auth;
  final SyncOrchestratorService _sync;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<StressDaySummary> summary = Rxn<StressDaySummary>();
  final RxnInt batteryPercent = RxnInt();
  final RxBool infoOpen = false.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the battery and then the day's stress summary.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    batteryPercent.value = await _readBattery();
    try {
      summary.value = await _trends.stressDay(dayKey);
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      status.value = LoadStatus.failed;
    }
  }

  /// The page state Pen names, from the loaded data.
  StressPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return StressPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return StressPageState.error;
      case LoadStatus.ready:
        break;
    }
    final data = summary.value;
    if (data == null) return StressPageState.noData;
    if (data.wholeDay.total == 0 && data.average == null) {
      return StressPageState.noData;
    }
    if (data.wholeDay.total == 1) return StressPageState.oneSample;
    if (!data.duringSleep.hasData) return StressPageState.noSleepStress;
    return StressPageState.loaded;
  }

  /// `Mon 30 Nov`.
  String get title {
    try {
      return _titleFormat.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  int? get latestValue => summary.value?.latestValue?.round();

  DateTime? get latestAt => summary.value?.latestAt;

  StressZone? get latestZone {
    final value = latestValue;
    return value == null ? null : stressZoneOf(value.toDouble());
  }

  List<StressHourPoint> get halfHours =>
      summary.value?.halfHours ?? const <StressHourPoint>[];

  SleepSession? get sleep => summary.value?.sleep;

  StressZoneBreakdown get wholeDay =>
      summary.value?.wholeDay ?? const StressZoneBreakdown.empty();

  StressZoneBreakdown get duringSleep =>
      summary.value?.duringSleep ?? const StressZoneBreakdown.empty();

  int get wholeDayHours => (wholeDay.total / 60).round();

  void openInfo() => infoOpen.value = true;

  void closeInfo() => infoOpen.value = false;

  /// Connects the strap, then reloads the day whatever the run reports.
  Future<void> syncNow() async {
    try {
      await _sync.connect();
    } catch (error) {
      AppLogger.instance.log('Stress sync failed', tag: 'stress', error: error);
    }
    await load();
  }

  void openTrends() => Get.toNamed('${Routes.trends}?metric=stress');

  Future<int?> _readBattery() async {
    try {
      return await _auth.readBattery();
    } catch (_) {
      return null;
    }
  }
}
