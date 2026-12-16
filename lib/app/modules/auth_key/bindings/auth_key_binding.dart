import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';

/// Registers the Auth key controller over the services from main.dart, for
/// both the setup step and You & settings.
class AuthKeyBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AuthKeyController>(
      () => AuthKeyController(
        setup: Get.find<SetupStateService>(),
        sync: Get.find<SyncOrchestratorService>(),
        zepp: Get.find<ZeppSignInService>(),
      ),
    );
  }
}
