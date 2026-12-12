import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/feedback_service.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/modules/help/controllers/help_controller.dart';

/// Registers the Help controller over the services from main.dart.
class HelpBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HelpController>(
      () => HelpController(
        feedback: Get.find<FeedbackService>(),
        pending: Get.find<FeedbackPendingStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        version: Get.find<AppVersionService>(),
        readLogLines: AppLogger.instance.readAllLines,
      ),
    );
  }
}
