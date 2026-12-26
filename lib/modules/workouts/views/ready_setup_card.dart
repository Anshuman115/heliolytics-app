// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

/// What the next workout of this sport can be set to: the Outdoor switch of a
/// sport that can record a route, and the heart rate the strap buzzes above.
class ReadySetupCard extends StatelessWidget {
  const ReadySetupCard({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp4,
      ),
      child: Obx(
        () => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (controller.sport.gps) ...[
              _outdoorRow(colors),
              Divider(height: 1, thickness: 1, color: colors.line),
            ],
            _buzzRow(colors),
          ],
        ),
      ),
    );
  }

  Widget _outdoorRow(TdColors colors) {
    final outdoor = controller.setup.value.outdoor;
    final sub = controller.locationOff
        ? ReadyCopy.locationOffSub
        : outdoor
        ? ReadyCopy.outdoorSub
        : ReadyCopy.indoorSub;
    return Container(
      constraints: const BoxConstraints(minHeight: 51),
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
                Text(ReadyCopy.outdoor, style: _title(colors)),
                Text(
                  sub,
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
    );
  }

  Widget _buzzRow(TdColors colors) {
    final limit = controller.setup.value.buzzAbove;
    return TdTap(
      onTap: controller.setupLoaded.value ? controller.openBuzzSheet : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: TdTap.minReach),
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
        child: Row(
          children: [
            Icon(TdIcons.vibrate, size: 18, color: colors.acx),
            const SizedBox(width: TdSize.sp12),
            Expanded(child: Text(ReadyCopy.buzzAbove, style: _title(colors))),
            const SizedBox(width: TdSize.sp10),
            Text(
              limit == null ? ReadyCopy.buzzOff : ReadyCopy.bpmLimit(limit),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
              ),
            ),
            const SizedBox(width: TdSize.sp10),
            Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
          ],
        ),
      ),
    );
  }

  TextStyle _title(TdColors colors) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsBody,
    fontWeight: TdWeight.fwSemibold,
    color: colors.ink,
    height: 18 / TdSize.fsBody,
  );
}
