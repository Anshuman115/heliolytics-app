import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/time_to_recover_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Time to recover controller over the services from main.dart.
class TimeToRecoverBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TimeToRecoverController>(
      () => TimeToRecoverController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        summary: Get.find<RecoveryTimeSummaryService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
