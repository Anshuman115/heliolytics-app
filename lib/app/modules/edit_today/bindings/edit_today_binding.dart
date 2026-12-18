import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/app/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Edit Today controller and the Today page it edits.
class EditTodayBinding extends Bindings {
  /// The tag the Edit Today route keeps its Today controller under, so the
  /// shell's home tab never shares it.
  static const String todayTag = 'edit-today-today';

  @override
  void dependencies() {
    final dayKey = Get.parameters[Routes.dayKeyParam] ?? todayDayKey();
    Get.lazyPut<TodayController>(
      () => TodayBinding.create(initialDayKey: dayKey),
      tag: todayTag,
    );
    Get.lazyPut<EditTodayController>(
      () => EditTodayController(
        storage: Get.find<TodayLayoutStorage>(),
        notes: Get.find<NotesService>(),
        dayKey: dayKey,
      ),
    );
  }
}
