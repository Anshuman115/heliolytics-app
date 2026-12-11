import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Energy controller over the services from main.dart.
class EnergyBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<EnergyController>(
      () => EnergyController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        energy: Get.find<EnergyService>(),
        sleep: Get.find<SleepService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
