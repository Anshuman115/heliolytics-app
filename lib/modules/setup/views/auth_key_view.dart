// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_link_row.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Auth key: paste the 32-character strap key kept on this phone. The key
/// entry and its save are the ones You & settings › Auth key uses, on the same
/// controller; the card, notes and footer are this step's own OpenPencil
/// frame.
class AuthKeyView extends GetView<AuthKeyController> {
  const AuthKeyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = this.controller;
      final state = controller.state;
      final hasText = controller.hasKey;
      final invalid =
          state == AuthKeyPageState.wrongLength ||
          state == AuthKeyPageState.notHex;
      final saving = state == AuthKeyPageState.saving;
      final saveFailed = state == AuthKeyPageState.saveFailed;
      final enabled = hasText && !invalid && !saving;
      final footer = !hasText
          ? 'Paste your 32-character key.'
          : invalid
          ? 'Fix the key to save.'
          : null;
      final filled = controller.keyChars > AuthKeyController.keyLength
          ? AuthKeyController.keyLength
          : controller.keyChars;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.auth),
        activeSegment: SetupWizard.stepNumber(Routes.auth),
        onBack: () => setupBack(Routes.auth),
        titleLines: const ['Enter your', 'strap key'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            const _FoundNote(),
            _KeyCard(
              controller: controller,
              state: state,
              filled: filled,
              saving: saving,
            ),
            if (saveFailed) const _SaveFailedBanner(),
            ZeppLinkRow(
              enabled: controller.canSignInWithZepp,
              fetched: state == AuthKeyPageState.filledFromZepp,
              onKey: controller.fillFromZepp,
            ),
            const Spacer(),
            _StoredNote(
              state == AuthKeyPageState.filledFromZepp
                  ? ZeppSignInCopy.filledNote
                  : 'stored on this device',
            ),
          ],
        ),
        action: SetupCta(
          action: TdButton.setup(
            label: saving
                ? 'Saving…'
                : saveFailed
                ? 'Try again'
                : 'Save key',
            icon: saving
                ? TdIcons.loader
                : saveFailed
                ? TdIcons.refreshCw
                : TdIcons.check,
            disabled: !enabled,
            onPressed: enabled
                ? () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    unawaited(controller.save());
                  }
                : null,
          ),
          footer: footer == null ? null : _KeyFooter(footer),
        ),
      );
    });
  }
}

class _FoundNote extends StatelessWidget {
  const _FoundNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      'Found in the Zepp app.',
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
  }
}

class _StoredNote extends StatelessWidget {
  const _StoredNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: TdSize.fsH3,
        fontWeight: TdWeight.fwSemibold,
        height: 28 / TdSize.fsH3,
        color: colors.acx,
      ),
    );
  }
}

class _KeyFooter extends StatelessWidget {
  const _KeyFooter(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: double.infinity,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwRegular,
          height: 14 / TdSize.fsCaption,
          color: colors.mut,
        ),
      ),
    );
  }
}

/// The step's key card: the shared key block, then the 32-dot fill meter and
/// the saving line.
class _KeyCard extends StatelessWidget {
  const _KeyCard({
    required this.controller,
    required this.state,
    required this.filled,
    required this.saving,
  });

  final AuthKeyController controller;
  final AuthKeyPageState state;
  final int filled;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          AuthKeyKeyBlock(controller: controller, state: state),
          Column(
            spacing: TdSize.sp5,
            children: [
              for (var row = 0; row < 2; row++)
                Row(
                  spacing: TdSize.sp4,
                  children: [
                    for (var column = 0; column < 16; column++)
                      Flexible(
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: row * 16 + column < filled
                                ? colors.ac
                                : colors.dl,
                            borderRadius: BorderRadius.circular(TdSize.rXs),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (saving) const _KeySavingRow(),
        ],
      ),
    );
  }
}

class _KeySavingRow extends StatelessWidget {
  const _KeySavingRow();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Icon(TdIcons.loader, size: 16, color: colors.acx),
        Expanded(
          child: Text(
            'Saving on this device…',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              height: 17 / TdSize.fsLabel,
              color: colors.mut,
            ),
          ),
        ),
      ],
    );
  }
}

class _SaveFailedBanner extends StatelessWidget {
  const _SaveFailedBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.onac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.lock, size: 22, color: colors.ac),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  'Key not saved',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwBold,
                    height: 20 / TdSize.fsTitleSm,
                    color: colors.onac,
                  ),
                ),
                Text(
                  'Storage refused it. Try again.',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    height: 15 / TdSize.fsSm,
                    color: colors.onac.withValues(alpha: 0.72),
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
