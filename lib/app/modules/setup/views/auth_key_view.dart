// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_link_row.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Setup step: paste the 32-character strap key kept on this phone. The key
/// entry is the one You & settings › Auth key uses, on the same controller.
class AuthKeyView extends GetView<AuthKeyController> {
  const AuthKeyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final saving = state == AuthKeyPageState.saving;
      final saveFailed = state == AuthKeyPageState.saveFailed;
      return SetupWizardLayout(
        stepLabel: 'STEP 1 OF 5',
        activeSegment: 1,
        onBack: () => setupBack(Routes.auth),
        titleLines: const ['Enter your', 'strap key'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            AuthKeyKeyBlock(controller: controller, state: state),
            ZeppLinkRow(
              enabled: controller.canSignInWithZepp,
              fetched: state == AuthKeyPageState.filledFromZepp,
              onKey: controller.fillFromZepp,
            ),
            TdHandNote(
              state == AuthKeyPageState.filledFromZepp
                  ? ZeppSignInCopy.filledNote
                  : AuthKeyCopy.note,
            ),
            const Spacer(),
            if (saveFailed)
              const TdBanner(
                icon: TdIcons.shieldAlert,
                title: AuthKeyCopy.failedTitle,
                subtitle: AuthKeyCopy.failedSubtitle,
                size: TdBannerSize.problemCard,
              ),
          ],
        ),
        action: SetupCta(
          action: TdButton.setup(
            label: saving
                ? AuthKeyCopy.saving
                : saveFailed
                ? 'Try again'
                : 'Save key',
            icon: saving
                ? TdIcons.loader
                : saveFailed
                ? TdIcons.refreshCw
                : TdIcons.check,
            disabled: state == AuthKeyPageState.empty || saving,
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              unawaited(controller.save());
            },
          ),
        ),
      );
    });
  }
}
