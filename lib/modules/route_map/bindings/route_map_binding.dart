import 'package:get/get.dart';

import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/modules/route_map/controllers/route_map_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

class RouteMapBinding extends Bindings {
  @override
  void dependencies() {
    final id = Get.parameters[Routes.idParam] ?? '';
    Get.lazyPut<RouteMapController>(
      () => RouteMapController(
        id: id,
        activities: Get.find<ActivitiesService>(),
      ),
    );
  }
}
