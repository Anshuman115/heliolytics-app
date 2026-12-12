import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';

/// Registers the Backup controller over the services from main.dart.
class BackupBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<BackupController>(
      () => BackupController(
        exports: Get.find<ExportService>(),
        imports: Get.find<ImportService>(),
        settings: Get.find<BackupSettingsStorage>(),
        capabilities: Get.find<BackupCapabilitiesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
