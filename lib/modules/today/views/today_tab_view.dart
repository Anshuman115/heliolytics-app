import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

class TodayTabView extends GetView<TodayController> {
  const TodayTabView({super.key, this.onOpenActivity});

  final VoidCallback? onOpenActivity;

  @override
  String get tag => TodayBinding.tag;

  @override
  Widget build(BuildContext context) => TodayView(
    tag: tag,
    onOpenActivity: onOpenActivity,
    onEdit: () =>
        Get.toNamed<void>(Routes.editTodayFor(controller.displayedDayKey)),
  );
}
