import 'package:get/get.dart';

import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';

class RecoveryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<RecoveryController>(
      () => RecoveryController(
        Get.find<DailyMetricsService>(),
        notes: Get.find<NotesService>(),
        sync: Get.find<SyncOrchestratorService>(),
        dayKey: Get.parameters[Routes.dayKeyParam],
      ),
    );
  }
}
