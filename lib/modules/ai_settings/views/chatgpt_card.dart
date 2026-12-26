// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';

/// The ChatGPT sign-in: the button, the wait for the browser, or the account.
class ChatGptCard extends StatelessWidget {
  const ChatGptCard({super.key, required this.controller});

  final AiSettingsController controller;

  /// Says once, after the first sign-in, who pays for what is asked here.
  static Future<void> welcome(BuildContext context) => AiDialog.open<void>(
    context,
    AiDialog(
      leading: const _Logo(),
      title: AiSettingsCopy.welcomeTitle,
      body: AiSettingsCopy.welcomeBody,
      actions: [
        TdButton(
          label: AiSettingsCopy.gotIt,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Obx(
    () => switch (controller.signInStep.value) {
      ChatGptStep.idle when controller.chatGptReady => _account(),
      ChatGptStep.idle => _signedOut(),
      final step => _running(step),
    },
  );

  Widget _running(ChatGptStep step) => AiCard(
    children: [
      AiText.title(switch (step) {
        ChatGptStep.starting => AiSettingsCopy.opening,
        ChatGptStep.finishing => AiSettingsCopy.finishing,
        _ => AiSettingsCopy.waiting,
      }),
      if (step == ChatGptStep.waiting)
        const AiText.body(AiSettingsCopy.waitingBody),
      // The answer is on its way to the server, so there is nothing to stop.
      if (step != ChatGptStep.finishing)
        TdButton(
          label: AiSettingsCopy.cancel,
          kind: ButtonKind.secondary,
          onPressed: controller.cancelSignIn,
        ),
    ],
  );

  Widget _signedOut() {
    final account = controller.settings?.chatgpt;
    final again = account?.needsSignIn ?? false;
    final failure = controller.signInFailure.value;
    return AiCard(
      children: [
        AiText.title(
          again ? AiSettingsCopy.needsSignIn : AiSettingsCopy.planTitle,
        ),
        if (account?.email case final email? when again)
          AiText.body('${AiSettingsCopy.lastSignedInAs} $email'),
        AiText.body(
          again ? AiSettingsCopy.needsSignInBody : AiSettingsCopy.planBody,
        ),
        if (failure != null)
          SetupFieldError(
            AiSettingsCopy.signInFailure(
              failure,
              offline: controller.offline,
              renewing: again,
            ),
          ),
        ChatGptButton(
          label: AiSettingsCopy.continueWithChatGpt,
          onPressed: controller.work.value == null
              ? () => unawaited(controller.signIn())
              : null,
        ),
        if (again) ..._signOut(),
      ],
    );
  }

  /// The way out of an account, and to another one.
  List<Widget> _signOut() {
    final leaving = controller.work.value == AiWork.signingOut;
    return [
      TdButton(
        label: leaving ? AiSettingsCopy.signingOut : AiSettingsCopy.signOut,
        icon: leaving ? TdIcons.loader : null,
        kind: ButtonKind.secondary,
        onPressed: controller.work.value == null
            ? () => unawaited(controller.signOut())
            : null,
      ),
      const AiText.body(AiSettingsCopy.signOutNote),
    ];
  }

  Widget _account() {
    final email = controller.settings?.chatgpt.email;
    return AiCard(
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            const _Logo(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiText.body(
                    email == null
                        ? AiSettingsCopy.planTitle
                        : AiSettingsCopy.signedInAs,
                  ),
                  AiText.title(email ?? AiSettingsCopy.signedIn),
                ],
              ),
            ),
          ],
        ),
        const AiText.body(AiSettingsCopy.planBody),
        ..._signOut(),
      ],
    );
  }
}

/// `Using ChatGPT plan` with the link to the plan's usage.
class ChatGptPlanRow extends StatelessWidget {
  const ChatGptPlanRow({super.key});

  @override
  Widget build(BuildContext context) => const Wrap(
    spacing: TdSize.sp10,
    runSpacing: TdSize.sp6,
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AiText.body(AiSettingsCopy.usingPlan),
      TdPill(
        label: AiSettingsCopy.manageUsage,
        icon: TdIcons.externalLink,
        tone: PillTone.well,
        onTap: openChatGptUsage,
      ),
    ],
  );
}

/// OpenAI's sign-in button. Its colours, font and sizes are theirs, not the
/// app's.
class ChatGptButton extends StatelessWidget {
  const ChatGptButton({super.key, required this.label, this.onPressed});

  final String label;

  /// Null draws the button faded.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final stacked = tdStackedText(context);
    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: TdTap(
        control: true,
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF171717) : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: dark ? const Color(0xFF525252) : const Color(0xFFD4D4D4),
            ),
          ),
          child: Flex(
            direction: stacked ? Axis.vertical : Axis.horizontal,
            mainAxisSize: stacked ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              const _Logo(),
              Flexible(
                child: Text(
                  label,
                  textAlign: stacked ? TextAlign.center : null,
                  style: TextStyle(
                    fontFamily: 'sans-serif',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: dark
                        ? const Color(0xFFFFFFFF)
                        : const Color(0xFF171717),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SvgPicture.asset(
      'assets/branding/chatgpt-logo-${dark ? 'white' : 'black'}.svg',
      width: 20,
      height: 20,
      excludeFromSemantics: true,
    );
  }
}
