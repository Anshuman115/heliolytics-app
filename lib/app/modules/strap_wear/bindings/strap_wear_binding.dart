import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/strap_wear_contact_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/modules/strap_wear/controllers/strap_wear_controller.dart';

/// Registers the Wear controller over the services from main.dart.
class StrapWearBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapWearController>(
      () => StrapWearController(
        band: Get.find<BandSessionService>(),
        wear: Get.find<WearSegmentsService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        contact: Get.find<StrapWearContactService>(),
        permission: Get.find<NotificationPermission>(),
        find: Get.find<FindDeviceService>(),
      ),
    );
  }
}
