import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';

/// Registers the Phone alert options controller over the services from
/// main.dart. It stays alive across the three pages so a draft edited on
/// one page is the draft the next page shows.
class PhoneAlertOptionsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PhoneAlertOptionsController>(
      fenix: true,
      () => PhoneAlertOptionsController(
        options: Get.find<PhoneAlertOptionsService>(),
        alerts: Get.find<BandAlertsService>(),
        band: Get.find<BandSessionService>(),
        patterns: VibrationPatternService(
          log: (line) =>
              AppLogger.instance.log(line, tag: 'phone_alert_options'),
        ),
        permissions: Get.find<SetupPermissions>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
