import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/sync_interrupted_controller.dart';

class SyncInterruptedBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SyncInterruptedController>(
      () =>
          SyncInterruptedController(sync: Get.find<SyncOrchestratorService>()),
    );
  }
}
