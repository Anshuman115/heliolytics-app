import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';

/// Registers the Today controller over the services from main.dart.
class TodayBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TodayController>(create);
    Get.lazyPut<CheckInController>(createCheckIn);
    Get.lazyPut<StrapAlertController>(createStrapAlert);
    Get.lazyPut<YourWeekController>(createYourWeek);
  }

  /// The controller over the services main.dart registers. The shell's home
  /// tab builds its own tagged one from here.
  static TodayController create() => TodayController(
    metrics: Get.find<DailyMetricsService>(),
    sleep: Get.find<SleepService>(),
    activities: Get.find<ActivitiesService>(),
    normal: Get.find<YourNormalService>(),
    notes: Get.find<NotesService>(),
    trends: TrendsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      series: Get.find<MetricSeriesService>(),
      sleep: Get.find<SleepService>(),
      activities: Get.find<ActivitiesService>(),
    ),
    auth: Get.find<AuthKeyStorage>(),
    band: Get.find<BandSessionService>(),
    sync: Get.find<SyncOrchestratorService>(),
    cache: Get.find<DailyBundleCacheStorage>(),
    config: Get.find<ApiConfigStorage>(),
    connectivity: Get.find<ConnectivityState>(),
    reminder: Get.find<WindDownReminderStorage>(),
    layout: Get.find<TodayLayoutStorage>(),
    energy: Get.find<EnergyService>(),
    dailySteps: Get.find<StepsService>(),
    recovery: Get.find<RecoveryTimeService>(),
    week: Get.find<WeekSummaryService>(),
    health: Get.find<HealthMetricsService>(),
    liveHr: Get.find<LiveHrService>(),
    recorder: Get.find<WorkoutRecorderService>(),
  );

  /// Today's check-in card over the services main.dart registers.
  static CheckInController createCheckIn() => CheckInController(
    service: Get.find<CheckInsService>(),
    connectivity: Get.find<ConnectivityState>(),
    pending: Get.find<CheckInPendingStorage>(),
  );

  /// The day's strap alert row over the services main.dart registers.
  static StrapAlertController createStrapAlert() => StrapAlertController(
    nudges: Get.find<NudgesService>(),
    notes: Get.find<NotesService>(),
  );

  /// The week row, its story page and its day by day page. [dayKey] opens the
  /// page on another week; null draws the week of today.
  static YourWeekController createYourWeek({String? dayKey}) =>
      YourWeekController(
        week: Get.find<WeekSummaryService>(),
        metrics: Get.find<DailyMetricsService>(),
        steps: Get.find<StepsService>(),
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
        dayKey: dayKey,
      );
}
