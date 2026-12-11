import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';

/// Registers the Cloud API controller over the services from main.dart.
class CloudApiBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CloudApiController>(
      () => CloudApiController(
        storage: Get.find<ApiConfigStorage>(),
        api: Get.find<ApiService>(),
        refresh: Get.find<HealthDataRefreshCoordinator>(),
      ),
    );
  }
}
