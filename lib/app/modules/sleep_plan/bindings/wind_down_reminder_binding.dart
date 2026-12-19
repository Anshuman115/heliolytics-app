import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';

/// Registers the wind down reminder controller over the services from
/// main.dart.
class WindDownReminderBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<WindDownReminderController>(
      () => WindDownReminderController(
        sleep: Get.find<SleepService>(),
        notes: Get.find<NotesService>(),
        settings: Get.find<WindDownReminderStorage>(),
        notifications: Get.find<NotificationPermission>(),
        band: Get.find<BandSessionService>(),
        delivery: Get.find<WindDownDeliveryService>(),
        patterns: VibrationPatternService(
          log: (line) => AppLogger.instance.log(line, tag: 'wind_down'),
        ),
      ),
    );
  }
}
