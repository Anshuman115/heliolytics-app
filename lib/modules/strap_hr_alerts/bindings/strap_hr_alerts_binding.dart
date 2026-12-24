import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';

/// Registers the Heart-rate alerts controller over the services from
/// main.dart.
class StrapHrAlertsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapHrAlertsController>(
      () => StrapHrAlertsController(
        settings: Get.find<StrapHealthSettingsService>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
        afMonitoring: Get.find<AfMonitoringService>(),
      ),
    );
  }
}
