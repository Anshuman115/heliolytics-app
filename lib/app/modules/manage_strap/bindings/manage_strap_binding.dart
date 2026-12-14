import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/app/modules/manage_strap/controllers/manage_strap_controller.dart';

/// Registers the Manage strap controller over the services from main.dart.
class ManageStrapBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ManageStrapController>(
      () => ManageStrapController(
        band: Get.find<BandSessionService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        firmware: Get.find<StrapFirmwareService>(),
        setupState: Get.find<SetupStateService>(),
      ),
    );
  }
}
