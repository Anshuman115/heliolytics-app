// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The failed load: OpenPencil's error card with a retry and the Cloud API settings
/// entry.
class BodyError extends StatelessWidget {
  const BodyError({super.key, required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.all(TdSize.sp20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
            ),
          ),
          Text(
            BodyCopy.couldNotLoad,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 28 / TdSize.fsH3,
            ),
          ),
          Text(
            BodyCopy.bodyDidNotArrive,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          TdButton(
            label: BodyCopy.retry,
            icon: TdIcons.refreshCw,
            onPressed: controller.load,
          ),
          TdButton(
            label: BodyCopy.cloudApiSettings,
            kind: ButtonKind.secondary,
            onPressed: () => Get.toNamed<void>(Routes.cloudApi),
          ),
        ],
      ),
    );
  }
}
