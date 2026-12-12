import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Data dump controller over the strap session and the app
/// version from main.dart.
class DataDumpBinding extends Bindings {
  @override
  void dependencies() {
    final origin = Get.arguments is DataDumpOrigin
        ? Get.arguments as DataDumpOrigin
        : DataDumpOrigin.settings;
    Get.lazyPut<DataDumpController>(
      () => DataDumpController(
        origin: origin,
        dump: StrapDumpService(
          band: Get.find<BandSessionService>(),
          appVersion: () => Get.find<AppVersionService>().label,
        ),
      ),
    );
  }
}
