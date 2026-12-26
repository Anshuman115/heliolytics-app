// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup step 5: the first sync, which fetches everything the strap holds.
class FirstSyncView extends GetView<FirstSyncController> {
  const FirstSyncView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final starting = controller.starting.value;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupFirstSync),
        activeSegment: SetupWizard.stepNumber(Routes.setupFirstSync),
        onBack: () => setupBack(Routes.setupFirstSync),
        titleLines: const ['First sync', 'takes a while'],
        body: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            SetupLine('Everything the strap holds comes over.'),
            SetupTiles([
              (value: '30', label: 'min at most'),
              (value: 'All', label: 'history'),
              (value: 'Once', label: 'then only new'),
            ]),
            SetupLine('Keep the strap close and the app open.'),
            SetupAreasCard('WHAT COMES OVER'),
            Spacer(),
            SetupNote('worth the wait'),
          ],
        ),
        action: SetupCta(
          action: starting
              ? const TdButton.setup(
                  label: 'Starting sync…',
                  icon: TdIcons.loader,
                  disabled: true,
                )
              : TdButton.setup(
                  label: 'Start syncing',
                  icon: TdIcons.download,
                  onPressed: () => unawaited(controller.start()),
                ),
          footer: FittedBox(
            fit: BoxFit.scaleDown,
            child: starting
                ? TdPill(
                    label: 'Sync details',
                    tone: PillTone.well,
                    onTap: () =>
                        unawaited(Get.toNamed<void>(Routes.syncKinds)),
                  )
                : TdPill(
                    label: 'Save a data dump first',
                    tone: PillTone.well,
                    onTap: controller.openDataDump,
                  ),
          ),
        ),
      );
    });
  }
}
