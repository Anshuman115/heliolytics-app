import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/modules/strap_battery/controllers/strap_battery_controller.dart';

/// Registers the Battery controller over the services from main.dart.
class StrapBatteryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapBatteryController>(
      () => StrapBatteryController(
        band: Get.find<BandSessionService>(),
        history: Get.find<BatteryHistoryService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        health: Get.find<StrapHealthConfigService>(),
        reminder: Get.find<StrapBatteryReminderService>(),
      ),
    );
  }
}
