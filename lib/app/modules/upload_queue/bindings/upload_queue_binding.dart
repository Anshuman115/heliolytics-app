import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/app/modules/upload_queue/controllers/upload_queue_controller.dart';

/// Registers the Upload queue controller over the services from main.dart.
class UploadQueueBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UploadQueueController>(
      () => UploadQueueController(
        sync: Get.find<SyncOrchestratorService>(),
        queue: Get.find<StrapUploadQueueService>(),
        connectivity: Get.find<ConnectivityState>(),
        preferences: Get.find<UploadPreferencesStorage>(),
        network: Get.find<UploadNetworkGate>(),
      ),
    );
  }
}
