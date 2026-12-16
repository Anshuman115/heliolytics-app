// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The three pills under the signals: Vitals, Breathing and Regularity.
class NightLinks extends StatelessWidget {
  const NightLinks({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 27,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          TdPill(
            label: NightCopy.vitals,
            tone: PillTone.well,
            onTap: controller.openVitals,
          ),
          TdPill(
            label: NightCopy.breathing,
            tone: PillTone.well,
            onTap: () => Get.toNamed<void>(Routes.breathing(controller.dayKey)),
          ),
          TdPill(
            label: NightCopy.regularity,
            tone: PillTone.well,
            onTap: () =>
                Get.toNamed<void>(Routes.regularity(controller.dayKey)),
          ),
        ],
      ),
    );
  }
}
