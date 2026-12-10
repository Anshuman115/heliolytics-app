import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';

class FirstSyncBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<FirstSyncController>(
      () => FirstSyncController(sync: Get.find<SyncOrchestratorService>()),
    );
  }
}
