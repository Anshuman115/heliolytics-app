import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/strap_actions/controllers/strap_actions_controller.dart';

/// Registers the Strap actions controller over the services from main.dart.
class StrapActionsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapActionsController>(
      () => StrapActionsController(
        band: Get.find<BandSessionService>(),
        auth: Get.find<AuthKeyStorage>(),
        background: Get.find<StrapActionsBackgroundService>(),
        restartService: Get.find<StrapRestartService>(),
        phone: Get.find<PhoneSettingsService>(),
        setupState: Get.find<SetupStateService>(),
      ),
    );
  }
}
