import 'package:get/get.dart';

import 'package:heliolytics/app/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the week story page's own controller over the services from
/// main.dart.
///
/// The page keeps its controller under [tag], so the week picker and the two
/// screens never move the Today card's copy.
class YourWeekBinding extends Bindings {
  /// The tag that keeps the page's controller apart from the Today card's.
  static const String tag = 'yourWeekPage';

  @override
  void dependencies() {
    Get.put<YourWeekController>(
      TodayBinding.createYourWeek(dayKey: Get.parameters[Routes.dayKeyParam]),
      tag: tag,
    );
  }
}
