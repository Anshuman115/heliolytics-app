// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_copy.dart';

/// The Sleep score title bar: back, the screen or factor name, and info.
///
/// On the detail state the back arrow closes the detail instead of the page.
class SleepScoreHeader extends StatelessWidget {
  const SleepScoreHeader({
    super.key,
    required this.controller,
    required this.state,
  });

  final SleepScoreController controller;
  final SleepScorePageState state;

  @override
  Widget build(BuildContext context) {
    final detail = state == SleepScorePageState.detail;
    final title = detail
        ? (controller.detailFactor?.label ?? SleepScoreCopy.title)
        : SleepScoreCopy.title;
    return TdBackBar(
      title: title,
      onBack: detail ? controller.closeDetail : Get.back<void>,
      actions: [TdIconButton(icon: TdIcons.info, onPressed: () {})],
    );
  }
}
