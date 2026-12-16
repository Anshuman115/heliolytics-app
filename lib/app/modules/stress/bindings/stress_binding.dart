import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Stress controller over the services from main.dart.
class StressBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StressController>(
      () => StressController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        trends: Get.find<TrendsService>(),
        auth: Get.find<AuthKeyStorage>(),
        sync: Get.find<SyncOrchestratorService>(),
        notes: Get.find<NotesService>(),
      ),
    );
  }
}
