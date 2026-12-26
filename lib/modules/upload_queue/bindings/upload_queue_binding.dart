import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';

/// Registers the Upload queue controller over the services from main.dart.
class UploadQueueBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UploadQueueController>(
      () => UploadQueueController(
        sync: Get.find<SyncOrchestratorService>(),
        connectivity: Get.find<ConnectivityState>(),
        preferences: Get.find<UploadPreferencesStorage>(),
        network: Get.find<UploadNetworkGate>(),
        server: Get.find<ServerConnection>(),
      ),
    );
  }
}
