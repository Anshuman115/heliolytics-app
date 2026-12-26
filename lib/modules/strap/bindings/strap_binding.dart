import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';

/// Registers the Strap controller over the services from main.dart.
class StrapBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapController>(
      () => StrapController(
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
        health: Get.find<StrapHealthConfigService>(),
        auth: Get.find<AuthKeyStorage>(),
        find: Get.find<FindDeviceService>(),
        alarms: Get.find<StrapAlarmService>(),
        permissions: Get.find<SetupPermissions>(),
        settings: Get.find<StrapHealthSettingsService>(),
        detection: Get.find<StrapDetectionService>(),
        server: Get.find<ServerConnection>(),
      ),
    );
  }
}
