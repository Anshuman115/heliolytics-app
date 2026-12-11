// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';

/// Answers whether the live glance capsule is drawn, so a page can lay itself
/// out for a live workout without reaching into the live glance controller.
///
/// A page built without the shell, as tests and previews do, has no live
/// glance at all and gets `showing: false`.
class LiveGlanceVisibility extends StatelessWidget {
  const LiveGlanceVisibility({super.key, required this.builder});

  final Widget Function(BuildContext context, bool showing) builder;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<LiveGlanceController>()) {
      return builder(context, false);
    }
    return Obx(() {
      final controller = Get.find<LiveGlanceController>();
      return builder(context, controller.state != LiveGlanceState.none);
    });
  }
}
