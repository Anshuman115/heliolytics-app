// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_answer.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Why no question can be asked now, and the one way on.
///
/// [compact] is the short card under an open past chat, in the place of the
/// input.
class AskGateCard extends StatelessWidget {
  const AskGateCard({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final AskController controller;
  final bool compact;

  void _openSettings() => Get.toNamed<void>(Routes.aiSettings);

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (icon, title, line, setUp) = switch (controller.gate) {
      AskGate.serverTooOld => (
        TdIcons.server,
        AskCopy.gateOldTitle,
        AskCopy.gateOldLine,
        null,
      ),
      AskGate.offline => (
        TdIcons.cloudOff,
        AskCopy.offlineTitle,
        AskCopy.gateOfflineLine,
        null,
      ),
      AskGate.keyLost => (
        TdIcons.keyRound,
        AskCopy.gateKeyTitle,
        AskCopy.gateKeyLine,
        AskCopy.openSettings,
      ),
      AskGate.signInAgain => (
        TdIcons.keyRound,
        AskCopy.gateSignInTitle,
        AskCopy.gateSignInLine,
        AskCopy.openSettings,
      ),
      AskGate.turnedOff => (
        TdIcons.messagesSquare,
        AskCopy.gateOffTitle,
        AskCopy.gateOffLine,
        AskCopy.openSettings,
      ),
      AskGate.notEnabled => (
        TdIcons.messagesSquare,
        AskCopy.gateSetUpTitle,
        AskCopy.gateSetUpLine,
        AskCopy.setUp,
      ),
      AskGate.failed || AskGate.loading || AskGate.ready => (
        TdIcons.cloudOff,
        AskCopy.gateFailedTitle,
        AskCopy.problem(controller.settingsFailure.value!),
        null,
      ),
    };
    final action = setUp == null ? controller.loadSettings : _openSettings;
    if (compact) {
      return TdCard(
        padding: const EdgeInsets.all(TdSize.sp16),
        child: AskNotice(
          text: title,
          action: setUp ?? AskCopy.tryAgain,
          onAction: action,
        ),
      );
    }
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Icon(icon, size: 22, color: colors.onac),
            ),
          ),
          const SizedBox(height: TdSize.sp14),
          Text(
            title,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              letterSpacing: -0.5,
              height: 28 / TdSize.fsH3,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: TdSize.sp4),
          Text(
            line,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              height: 19 / TdSize.fsBody,
              color: colors.mut,
            ),
          ),
          const SizedBox(height: TdSize.sp16),
          TdButton(
            label: setUp ?? AskCopy.tryAgain,
            icon: setUp == null ? TdIcons.refreshCw : null,
            onPressed: action,
          ),
        ],
      ),
    );
  }
}
