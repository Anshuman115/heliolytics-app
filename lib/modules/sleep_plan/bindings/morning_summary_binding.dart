import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/morning_summary_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the morning summary controller over the services from main.dart.
class MorningSummaryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<MorningSummaryController>(
      () => MorningSummaryController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        sleep: Get.find<SleepService>(),
        notes: Get.find<NotesService>(),
      ),
    );
  }
}
