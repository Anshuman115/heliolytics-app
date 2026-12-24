// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_spinning.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// One reading the strap reports as off, with the action that turns it on.
class StrapReadingOffCard extends StatelessWidget {
  const StrapReadingOffCard({
    super.key,
    required this.controller,
    required this.setting,
  });

  final StrapController controller;
  final StrapHealthSetting setting;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final writing = controller.writing.value;
      // The off day's accent turns the warning tile orange on any day.
      return DayTone(
        state: TdDayState.off,
        child: TdBanner(
          icon: TdIcons.triangleAlert,
          title: StrapCopy.notRecorded(setting),
          subtitle:
              StrapCopy.settingFailure(controller.settingFailureFor(setting)) ??
              StrapCopy.turnedOffOnStrap,
          actionLabel: writing == setting
              ? StrapCopy.turningOn
              : StrapCopy.turnOn,
          onAction: writing != null || controller.settingsLocked
              ? null
              : () => unawaited(controller.turnOn(setting)),
        ),
      );
    });
  }
}

/// Workout detection and, when the strap reports it, live heart rate sharing.
class StrapSettingRows extends StatelessWidget {
  const StrapSettingRows({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final colors = context.td;
      final sharing = controller.sharing;
      final sending = controller.writing.value == StrapHealthSetting.broadcast;
      final locked = controller.settingsLocked;
      final failure = StrapCopy.settingFailure(
        controller.settingFailureFor(StrapHealthSetting.broadcast),
      );
      return TdCard(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp6,
          horizontal: TdSize.sp20,
        ),
        child: Column(
          children: [
            TdTap(
              onTap: () =>
                  unawaited(Get.toNamed<void>(Routes.strapWorkoutDetection)!),
              child: _Row(
                icon: TdIcons.footprints,
                title: StrapCopy.workoutDetection,
                subtitle: StrapCopy.workoutDetectionLine,
                state: StrapCopy.detectionState(controller.workoutDetection),
                trailing: Icon(
                  TdIcons.chevronRight,
                  size: 16,
                  color: colors.mut,
                ),
              ),
            ),
            if (sharing != null) ...[
              ColoredBox(
                color: colors.line,
                child: const SizedBox(width: double.infinity, height: 1),
              ),
              _Row(
                icon: TdIcons.heartPulse,
                title: StrapCopy.shareHeartRate,
                subtitle: failure ?? StrapCopy.shareHeartRateLine,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp8,
                  children: [
                    if (sending)
                      TdSpinning(
                        child: Icon(
                          TdIcons.loader,
                          size: 11,
                          color: colors.ink,
                        ),
                      ),
                    Opacity(
                      opacity: sending ? 0.45 : 1,
                      child: TdToggle(
                        label: StrapCopy.shareHeartRate,
                        value: sharing,
                        onChanged: locked
                            ? null
                            : (_) => unawaited(controller.toggleSharing()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.state,
  });

  /// Past this text scale the state no longer fits beside the title.
  static const double _stackedScale = 1.3;

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final String? state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > _stackedScale;
    final stateText = state == null
        ? null
        : Text(
            state!,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                if (stacked) ?stateText,
              ],
            ),
          ),
          if (!stacked) ?stateText,
          trailing,
        ],
      ),
    );
  }
}
