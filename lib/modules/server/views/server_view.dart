// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/modules/server/controllers/server_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup, first step: the address of the owner's server.
class ServerUrlView extends GetView<ServerController> {
  const ServerUrlView({super.key});

  static final Uri _guide = Uri.https(
    'heliolytics.anshuman115.in',
    '/self-hosting/',
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final empty = controller.address.value.trim().isEmpty;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupServer),
        activeSegment: SetupWizard.stepNumber(Routes.setupServer),
        onBack: () => setupBack(Routes.setupServer),
        titleLines: const ['Connect to', 'your server'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            const SetupLine('The address your server setup finished with'),
            _FieldCard(
              children: _addressField(
                controller,
                onSubmitted: controller.submitAddress,
              ),
            ),
            const Spacer(),
            const SetupNote('your data stays on it'),
          ],
        ),
        action: SetupCta(
          action: _SubmitButton(
            label: 'Continue',
            busyLabel: 'Checking',
            busy: controller.busy.value,
            disabled: empty,
            onPressed: controller.submitAddress,
          ),
          footer: TdTap(
            onTap: () =>
                launchUrl(_guide, mode: LaunchMode.externalApplication),
            child: const SetupCaption(
              'No server yet? See heliolytics.anshuman115.in',
            ),
          ),
        ),
      );
    });
  }
}

/// Setup, second half of the server step: the owner's password.
class ServerPasswordView extends GetView<ServerController> {
  const ServerPasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final signedIn = controller.staysSignedIn;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupPassword),
        activeSegment: SetupWizard.stepNumber(Routes.setupPassword),
        onBack: () => setupBack(Routes.setupPassword),
        titleLines: const ['Enter your', 'password'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            SetupLine(
              signedIn
                  ? 'Signed in to ${_hostOf(controller.address.value)}'
                  : 'For ${_hostOf(controller.address.value)}',
            ),
            _FieldCard(
              children: _passwordField(
                controller,
                onSubmitted: controller.submitPassword,
              ),
            ),
            const Spacer(),
            const SetupNote('you chose it on the server'),
          ],
        ),
        action: SetupCta(
          action: _SubmitButton(
            label: signedIn ? 'Continue' : 'Sign in',
            busyLabel: 'Signing in',
            busy: controller.busy.value,
            disabled: controller.password.value.isEmpty && !signedIn,
            onPressed: controller.submitPassword,
          ),
          footer: const SetupCaption(
            'Forgot it? Run ./heliolytics password on the server.',
          ),
        ),
      );
    });
  }
}

/// You › Server: a new address, or a new sign-in after the server signed this
/// phone out.
class ServerView extends GetView<ServerController> {
  const ServerView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final signedOut =
          controller.server.status.value == ServerStatus.signedOut;
      return SetupWizardLayout.backBar(
        backBar: const TdBackBar(title: 'Server'),
        titleLines: signedOut
            ? const ['Sign in', 'again']
            : const ['Your', 'server'],
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            SetupLine(
              signedOut
                  ? 'New data waits on this phone until you do'
                  : 'This phone is signed in',
            ),
            _FieldCard(
              children: [
                ..._addressField(controller),
                ..._passwordField(
                  controller,
                  onSubmitted: controller.submitBoth,
                ),
              ],
            ),
          ],
        ),
        action: SetupCta(
          action: _SubmitButton(
            label: 'Sign in',
            busyLabel: 'Signing in',
            busy: controller.busy.value,
            disabled:
                controller.address.value.trim().isEmpty ||
                controller.password.value.isEmpty,
            onPressed: controller.submitBoth,
          ),
          footer: const SetupCaption(
            'Forgot it? Run ./heliolytics password on the server.',
          ),
        ),
      );
    });
  }
}

String _hostOf(String address) => Uri.tryParse(address)?.host ?? address;

List<Widget> _addressField(
  ServerController controller, {
  Future<void> Function()? onSubmitted,
}) => [
  SetupField(
    label: 'Server URL',
    value: controller.address.value,
    hint: 'health.example.com',
    keyboardType: TextInputType.url,
    autofillHints: const [AutofillHints.url],
    onChanged: controller.setAddress,
    onSubmitted: onSubmitted == null ? null : () => unawaited(onSubmitted()),
    invalid: controller.addressProblem.value != null,
  ),
  if (controller.addressProblem.value case final problem?)
    SetupFieldError(problem),
];

List<Widget> _passwordField(
  ServerController controller, {
  required Future<void> Function() onSubmitted,
}) => [
  SetupField(
    label: 'Password',
    value: controller.password.value,
    hint: 'Your server password',
    obscured: controller.passwordHidden.value,
    onToggleObscured: controller.passwordHidden.toggle,
    autofillHints: const [AutofillHints.password],
    onChanged: controller.setPassword,
    onSubmitted: () => unawaited(onSubmitted()),
    invalid: controller.passwordProblem.value != null,
  ),
  if (controller.passwordProblem.value case final problem?)
    SetupFieldError(problem),
];

class _FieldCard extends StatelessWidget {
  const _FieldCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(TdSize.sp14),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp9,
        children: children,
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.label,
    required this.busyLabel,
    required this.busy,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final String busyLabel;
  final bool busy;
  final bool disabled;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) => TdButton.setup(
    label: busy ? busyLabel : label,
    icon: busy ? TdIcons.loader : TdIcons.arrowRight,
    disabled: disabled || busy,
    onPressed: () {
      FocusManager.instance.primaryFocus?.unfocus();
      unawaited(onPressed());
    },
  );
}
