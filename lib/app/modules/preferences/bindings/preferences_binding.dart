import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';

/// Registers the Preferences controller over the services from main.dart.
class PreferencesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PreferencesController>(
      () => PreferencesController(
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
        metrics: Get.find<HealthMetricsService>(),
        daily: Get.find<DailyMetricsService>(),
        sleep: Get.find<SleepService>(),
        numberStyle: Get.find<NumberStyleStorage>(),
        theme: Get.find<ThemeService>(),
        display: Get.find<DisplayPrefsService>(),
      ),
    );
  }
}
