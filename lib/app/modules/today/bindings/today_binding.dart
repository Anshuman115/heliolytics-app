import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';

/// Registers the Today controller over the services from main.dart.
class TodayBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TodayController>(create);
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
  );
}
