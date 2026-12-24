import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Stress controller over the services from main.dart.
class StressBinding extends Bindings {
  /// One controller per day, so a page opened over another day's shows its own.
  static String? get tag => Get.parameters[Routes.dayKeyParam];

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
      tag: tag,
    );
  }
}
