import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';

/// Registers the Settings hub controller over the services from main.dart.
class SettingsHubBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SettingsHubController>(
      () => SettingsHubController(
        profile: Get.find<ProfileService>(),
        version: Get.find<AppVersionService>(),
        connectivity: Get.find<ConnectivityState>(),
        display: Get.find<DisplayPrefsService>(),
        hrZones: Get.find<HrZonesService>(),
      ),
    );
  }
}
