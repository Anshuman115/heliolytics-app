import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';

/// Registers the Pattern page controller over the services from main.dart.
///
/// The route passes the row it edits as [Get.arguments]: a [PatternSlot]
/// on the call route, or the package name on the app route. Without
/// either the page edits the WhatsApp pattern.
class BandAlertPatternsBinding extends Bindings {
  @override
  void dependencies() {
    final slot = Get.arguments is PatternSlot
        ? Get.arguments as PatternSlot
        : PatternSlot.whatsApp;
    final packageId = Get.arguments is String ? Get.arguments as String : null;
    Get.lazyPut<BandAlertPatternsController>(
      () => BandAlertPatternsController(
        slot: slot,
        alerts: Get.find<BandAlertsService>(),
        band: Get.find<BandSessionService>(),
        patterns: VibrationPatternService(
          log: (line) =>
              AppLogger.instance.log(line, tag: 'band_alert_patterns'),
        ),
        packageId: packageId,
      ),
    );
  }
}
