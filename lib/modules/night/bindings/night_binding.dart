import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Night controller over the services from main.dart.
class NightBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<NightController>(
      () => NightController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        trends: Get.find<TrendsService>(),
        notes: Get.find<NotesService>(),
        sleep: Get.find<SleepService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
