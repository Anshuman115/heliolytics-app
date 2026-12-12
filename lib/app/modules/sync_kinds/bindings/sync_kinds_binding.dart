import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/sync_kinds/controllers/sync_kinds_controller.dart';

/// Registers the Sync details controller over the sync orchestrator from
/// main.dart.
class SyncKindsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SyncKindsController>(
      () => SyncKindsController(sync: Get.find<SyncOrchestratorService>()),
    );
  }
}
