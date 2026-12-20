import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/strap_alarms/controllers/strap_alarms_controller.dart';

/// Registers the Alarms controller over the services from main.dart.
class StrapAlarmsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapAlarmsController>(
      () => StrapAlarmsController(
        alarms: Get.find<StrapAlarmService>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
