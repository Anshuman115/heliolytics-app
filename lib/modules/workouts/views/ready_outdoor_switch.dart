// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

/// The Outdoor switch of a sport that can record a route.
class ReadyOutdoorSwitch extends StatelessWidget {
  const ReadyOutdoorSwitch({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final outdoor = controller.setup.value.outdoor;
    final sub = controller.locationOff
        ? ReadyCopy.locationOffSub
        : outdoor
        ? ReadyCopy.outdoorSub
        : ReadyCopy.indoorSub;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp4,
      ),
      child: Container(
        height: 51,
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(TdIcons.mapPin, size: 18, color: colors.acx),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    ReadyCopy.outdoor,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwSemibold,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ),
            ),
            TdToggle(
              label: ReadyCopy.outdoor,
              value: outdoor,
              onChanged: (_) => controller.toggleOutdoor(),
            ),
          ],
        ),
      ),
    );
  }
}
