import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';

/// Registers the Appearance controller over the phone storages from main.dart.
class AppearanceBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AppearanceController>(
      () => AppearanceController(
        numberStyle: Get.find<NumberStyleStorage>(),
        theme: Get.find<ThemeService>(),
      ),
    );
  }
}
