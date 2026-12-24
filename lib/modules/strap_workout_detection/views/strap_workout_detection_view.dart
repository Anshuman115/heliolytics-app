// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap_workout_detection/controllers/strap_workout_detection_controller.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_copy.dart';

/// Strap › Workout detection: the strap's own workout finding and how eager
/// it is.
class StrapWorkoutDetectionView
    extends GetView<StrapWorkoutDetectionController> {
  const StrapWorkoutDetectionView({super.key});

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(() {
        final colors = context.td;
        final enabled = controller.enabled;
        final sending = controller.sending.value;
        final failure = controller.failure.value;
        final footer = switch (enabled) {
          true => StrapWorkoutDetectionCopy.sensitivityHint,
          false => null,
          null => StrapWorkoutDetectionCopy.notReported,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            const StrapHeader(title: StrapWorkoutDetectionCopy.title),
            Text(
              StrapWorkoutDetectionCopy.state(enabled),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: enabled == null ? TdSize.fsDisplaySm : TdSize.fsHero,
                fontWeight: TdWeight.fwBold,
                letterSpacing: -2.5,
                color: colors.ink,
                height: 1,
              ),
            ),
            _SwitchCard(controller: controller),
            if (enabled == true) _SensitivityCard(controller: controller),
            if (failure != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  failure.message ?? StrapWorkoutDetectionCopy.writeFailed,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.mut, fontSize: TdSize.fsSm),
                ),
              ),
            if (sending)
              Center(
                child: TdSpinning(
                  child: Icon(TdIcons.loader, size: 16, color: colors.ink),
                ),
              ),
            if (footer != null)
              Text(
                footer,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 13 / TdSize.fsXs,
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({required this.controller});

  final StrapWorkoutDetectionController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sending = controller.sending.value;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp20,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(TdIcons.footprints, size: 20, color: colors.acx),
            Expanded(
              child: Text(
                StrapWorkoutDetectionCopy.detectWorkouts,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            Opacity(
              opacity: sending ? 0.45 : 1,
              child: TdToggle(
                label: StrapWorkoutDetectionCopy.detectWorkouts,
                value: controller.enabled ?? false,
                onChanged: sending
                    ? null
                    : (_) => unawaited(controller.toggle()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensitivityCard extends StatelessWidget {
  const _SensitivityCard({required this.controller});

  final StrapWorkoutDetectionController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sending = controller.sending.value;
    final selected = controller.sensitivity;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Text(
            StrapWorkoutDetectionCopy.sensitivityCaption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(TdSize.sp4),
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Row(
              spacing: TdSize.sp4,
              children: [
                for (final value in StrapDetectionSensitivity.values)
                  Expanded(
                    child: TdTap(
                      selected: value == selected,
                      onTap: sending || value == selected
                          ? null
                          : () => unawaited(controller.pickSensitivity(value)),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 28),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: value == selected ? colors.ink : null,
                          borderRadius: BorderRadius.circular(TdSize.rMd),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            StrapWorkoutDetectionCopy.sensitivity(value),
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsLabel,
                              fontWeight: TdWeight.fwBold,
                              color: value == selected ? colors.bg : colors.mut,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ),
                      ),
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
