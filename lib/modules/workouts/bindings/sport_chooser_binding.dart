import 'package:get/get.dart';

import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';

/// Registers the sport chooser over the services from main.dart. The route
/// carries the mode (`mode=change`) and the sport it replaces
/// (`current=<sportId>`).
class SportChooserBinding extends Bindings {
  static const String _modeParam = 'mode';
  static const String _currentParam = 'current';
  static const String _detailParam = 'detail';

  /// The tag the chooser's controller is registered under. The change chooser
  /// opens over the Ready page, which may itself sit over the chooser that
  /// started it: without its own tag it would get that one, in start mode.
  static String? get tag =>
      Get.parameters[_modeParam] == 'change' ? 'change' : null;

  @override
  void dependencies() {
    Get.lazyPut<SportChooserController>(() {
      return SportChooserController(
        activities: Get.find<ActivitiesService>(),
        history: Get.find<SportHistoryStorage>(),
        auth: Get.find<AuthKeyStorage>(),
        band: Get.find<BandSessionService>(),
        mode: Get.parameters[_modeParam] == 'change'
            ? SportChooserMode.change
            : SportChooserMode.start,
        currentSportId: Get.parameters[_currentParam],
        currentDetail: Get.parameters[_detailParam],
      );
    }, tag: tag);
  }
}
