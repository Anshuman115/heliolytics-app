// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/setup/controllers/sync_interrupted_controller.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Setup step 5 when the strap link dropped during the first sync.
class SyncInterruptedView extends GetView<SyncInterruptedController> {
  const SyncInterruptedView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return DayTone(
      state: TdDayState.off,
      child: Obx(
        () => SetupWizardLayout(
          stepLabel: setupStepLabel(Routes.setupFirstSync),
          activeSegment: SetupWizard.stepNumber(Routes.setupFirstSync),
          titleLines: const ['Sync', 'interrupted'],
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp18,
                  horizontal: TdSize.sp20,
                ),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(TdSize.rCard),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp12,
                  children: [
                    Icon(TdIcons.bluetoothOff, size: 28, color: colors.acx),
                    Text(
                      'Strap disconnected',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValue,
                        fontWeight: TdWeight.fwBold,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      'Reconnect to sync ${controller.days} days.',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                      ),
                    ),
                    Text(
                      'Your range is saved.',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SetupCta(
            action: controller.reconnecting.value
                ? const TdButton.setup(
                    label: 'Reconnecting…',
                    icon: TdIcons.loader,
                    disabled: true,
                  )
                : TdButton.setup(
                    label: 'Reconnect',
                    icon: TdIcons.bluetooth,
                    onPressed: () => unawaited(controller.reconnect()),
                  ),
          ),
        ),
      ),
    );
  }
}
