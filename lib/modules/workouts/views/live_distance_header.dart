// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

/// The Live · distance top row: minimise, the sport and strap line, and the
/// state chip.
class LiveDistanceHeader extends StatelessWidget {
  const LiveDistanceHeader({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final accent = LiveDistanceCopy.chipIsAccent(state);
    final status = LiveDistanceCopy.status(
      state: state,
      batteryPercent: controller.batteryPercent.value,
      accuracyM: controller.gpsAccuracyM,
      showStrap: controller.heartRateReason == null,
    );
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
          TdTap(
            label: LiveDistanceCopy.back,
            onTap: Get.back<void>,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Icon(TdIcons.chevronDown, size: 18, color: colors.ink),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  controller.sport.name,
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
                Text(
                  status,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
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
          TdPill(
            label: LiveDistanceCopy.chip(state),
            tone: accent ? PillTone.accent : PillTone.well,
            dotColor: accent ? colors.onac : colors.mut,
          ),
        ],
      ),
    );
  }
}
