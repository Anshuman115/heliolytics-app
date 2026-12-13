import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/diagnostics_controller.dart';

/// Registers the Diagnostics controller over the strap session from main.dart.
///
/// The find, pattern and dump services are built here, like the other pages
/// that own one run of them; only the session and auth storage are shared.
class DiagnosticsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DiagnosticsController>(
      () => DiagnosticsController(
        band: Get.find<BandSessionService>(),
        find: FindDeviceService(
          log: (line) => AppLogger.instance.log(line, tag: 'diagnostics'),
        ),
        patterns: VibrationPatternService(
          log: (line) => AppLogger.instance.log(line, tag: 'diagnostics'),
        ),
        dump: StrapDumpService(
          band: Get.find<BandSessionService>(),
          appVersion: () => Get.find<AppVersionService>().label,
          log: (line) => AppLogger.instance.log(line, tag: 'diagnostics'),
        ),
        auth: Get.find<AuthKeyStorage>(),
      ),
    );
  }
}
