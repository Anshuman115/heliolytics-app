import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';

/// Registers the wake buzz controller over the services from main.dart.
class WakeBuzzBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<WakeBuzzController>(
      () => WakeBuzzController(
        notes: Get.find<NotesService>(),
        settings: Get.find<WakeBuzzStorage>(),
        alarms: Get.find<StrapAlarmService>(),
        band: Get.find<BandSessionService>(),
      ),
    );
  }
}
