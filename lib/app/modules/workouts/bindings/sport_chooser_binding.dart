import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';

/// Registers the sport chooser over the services from main.dart. The route
/// carries the mode (`mode=change`) and the sport it replaces
/// (`current=<sportId>`).
class SportChooserBinding extends Bindings {
  static const String _modeParam = 'mode';
  static const String _currentParam = 'current';
  static const String _detailParam = 'detail';

  @override
  void dependencies() {
    Get.lazyPut<SportChooserController>(() {
      return SportChooserController(
        activities: Get.find<ActivitiesService>(),
        history: Get.find<SportHistoryStorage>(),
        auth: Get.find<AuthKeyStorage>(),
        mode: Get.parameters[_modeParam] == 'change'
            ? SportChooserMode.change
            : SportChooserMode.start,
        currentSportId: Get.parameters[_currentParam],
        currentDetail: Get.parameters[_detailParam],
      );
    });
  }
}
