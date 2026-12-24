// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The night's two actions, Adjust times and Delete: on the scored page and on
/// a trimmed night the server left unscored.
class SleepScoreActions extends StatelessWidget {
  const SleepScoreActions({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final id = controller.sessionId;
      return Row(
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: TdButton(
              label: SleepScoreCopy.adjustTimes,
              icon: TdIcons.pencil,
              kind: ButtonKind.secondary,
              onPressed: id == null
                  ? null
                  : () => Get.toNamed<void>(
                      Routes.adjustSleep(id, controller.dayKey),
                    ),
            ),
          ),
          Expanded(
            child: TdButton(
              label: SleepScoreCopy.delete,
              icon: TdIcons.trash2,
              kind: ButtonKind.secondary,
              onPressed: id == null
                  ? null
                  : () => Get.toNamed<void>(
                      Routes.deleteSleep(id, controller.dayKey),
                    ),
            ),
          ),
        ],
      );
    });
  }
}
