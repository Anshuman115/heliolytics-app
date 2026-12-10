// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The chooser's top row: back, the title and the strap status.
class SportChooserHeader extends StatelessWidget {
  const SportChooserHeader({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final title = controller.mode == SportChooserMode.start
        ? SportChooserCopy.startTitle
        : SportChooserCopy.changeTitle;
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
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: Get.back<void>,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Icon(TdIcons.chevronLeft, size: 18, color: colors.ink),
            ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          if (controller.strapReady.value)
            Padding(
              padding: const EdgeInsets.only(right: TdSize.sp4),
              child: Row(
                spacing: TdSize.sp6,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Text(
                    SportChooserCopy.strapReady,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
