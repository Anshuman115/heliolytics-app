// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_style.dart';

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: detail ? controller.closeDetail : Get.back<void>,
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: scoreSans(
                size: TdSize.fsTitle,
                weight: TdWeight.fwBold,
                color: context.td.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          TdIconButton(icon: TdIcons.info, onPressed: () {}),
        ],
      ),
    );
  }
}
