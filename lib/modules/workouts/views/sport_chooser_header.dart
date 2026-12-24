// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_copy.dart';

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
    return Obx(() {
      final connected = controller.strapConnected.value;
      return TdBackBar(
        title: title,
        actions: [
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
                    connected ? SportChooserCopy.strapReady : ReadyCopy.noStrap,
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
      );
    });
  }
}
