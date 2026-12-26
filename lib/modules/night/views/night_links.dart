// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The pills under the signals: Vitals, Breathing, Regularity, Plan, What
/// shaped it and Morning, wrapped to the width.
class NightLinks extends StatelessWidget {
  const NightLinks({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final links = <(String, VoidCallback)>[
      (NightCopy.vitals, controller.openVitals),
      (
        NightCopy.breathing,
        () => Get.toNamed<void>(Routes.breathing(controller.dayKey)),
      ),
      (
        NightCopy.regularity,
        () => Get.toNamed<void>(Routes.regularity(controller.dayKey)),
      ),
      (NightCopy.plan, () => Get.toNamed<void>(Routes.sleepPlan)),
      (
        NightCopy.whatShapedIt,
        () => Get.toNamed<void>(Routes.sleepScoreFor(controller.dayKey)),
      ),
      (
        NightCopy.morning,
        () => Get.toNamed<void>(
          '${Routes.sleepMorning}?${Routes.dayKeyParam}='
          '${Uri.encodeQueryComponent(controller.dayKey)}',
        ),
      ),
    ];
    final pillHeight =
        2 * TdSize.sp6 +
        tdScaledLine(context, line: TdSize.sp15, fontSize: TdSize.fsSm);
    return Wrap(
      spacing: TdSize.sp8,
      // The rows stand a finger apart, so no pill takes its neighbour's taps.
      runSpacing: math.max(TdSize.sp10, TdTap.minReach - pillHeight),
      children: [
        for (final (label, onTap) in links)
          TdPill(label: label, tone: PillTone.well, onTap: onTap),
      ],
    );
  }
}
