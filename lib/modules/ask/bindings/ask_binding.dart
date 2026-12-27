import 'package:get/get.dart';

import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';

/// Registers the Ask controller over the services from main.dart.
class AskBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AskController>(
      () => AskController(
        ask: Get.find<AskService>(),
        settings: Get.find<AiSettingsService>(),
        connectivity: Get.find<ConnectivityState>(),
        daily: Get.find<DailyMetricsService>(),
        sleep: Get.find<SleepService>(),
        activities: Get.find<ActivitiesService>(),
        dayKey: Get.find<TodayDayKeyService>(),
      ),
    );
  }
}
