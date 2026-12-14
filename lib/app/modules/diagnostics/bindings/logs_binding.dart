import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

/// Registers the Logs controller over the process-wide logger.
class LogsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<LogsController>(
      () => LogsController(logger: AppLogger.instance),
    );
  }
}
