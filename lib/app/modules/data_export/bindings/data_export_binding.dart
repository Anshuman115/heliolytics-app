import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';

/// Registers the Data export controller over the services from main.dart.
class DataExportBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DataExportController>(
      () => DataExportController(
        exports: Get.find<ExportService>(),
        capabilities: Get.find<BackupCapabilitiesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
