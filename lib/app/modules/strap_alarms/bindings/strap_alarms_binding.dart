import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';

/// Registers the Alarms controller over the services from main.dart.
class StrapAlarmsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapAlarmsController>(
      () => StrapAlarmsController(
        sleep: Get.find<SleepService>(),
        settings: Get.find<WakeBuzzStorage>(),
        alarms: Get.find<StrapAlarmService>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
