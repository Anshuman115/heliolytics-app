import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/strap_off_body/controllers/strap_off_body_controller.dart';

/// Registers the Off-body reminder controller over the services from
/// main.dart.
class StrapOffBodyBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapOffBodyController>(
      () => StrapOffBodyController(
        offBody: Get.find<StrapOffBodyService>(),
        notifications: Get.find<NotificationPermission>(),
        band: Get.find<BandSessionService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
