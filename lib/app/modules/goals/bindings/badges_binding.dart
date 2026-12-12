import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/rewards_service.dart';
import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';
import 'package:heliolytics/app/modules/goals/controllers/badges_controller.dart';

/// Registers the Badges controller over the services from main.dart.
class BadgesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<BadgesController>(
      () => BadgesController(
        rewards: Get.find<RewardsService>(),
        seen: Get.find<BadgeSeenStorage>(),
      ),
    );
  }
}
