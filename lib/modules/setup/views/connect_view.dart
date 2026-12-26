// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup step 4, second half: connect to the strap picked in the scan.
class ConnectView extends GetView<ConnectController> {
  const ConnectView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state.value;
      final keyRejected =
          state == ConnectState.failed &&
          controller.failure.value == BandFailure.keyRejected;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupConnect),
        activeSegment: SetupWizard.stepNumber(Routes.setupConnect),
        onBack: () {
          unawaited(controller.cancelAttempt());
          setupBack(Routes.setupConnect);
        },
        titleLines: switch (state) {
          ConnectState.connecting => const ['Connecting', 'to your strap'],
          ConnectState.authenticating => const ['Checking', 'your key'],
          ConnectState.retrying => const ['Trying', 'again'],
          ConnectState.failed => const ["Couldn't", 'connect'],
          ConnectState.connected => const ["You're", 'connected'],
        },
        body: _ConnectBody(
          state: state,
          strapLabel: _strapLabel,
          battery: controller.battery.value,
          failureMessage: controller.failureMessage.value,
          keyRejected: keyRejected,
        ),
        action: SetupCta(action: _action(state, keyRejected: keyRejected)),
      );
    });
  }

  /// The advertised name saved when the strap was picked; without one, the
  /// last four characters of its address.
  String get _strapLabel {
    final name = controller.strapName.value?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final mac = controller.strapMac.value ?? '';
    if (mac.length < 4) return mac;
    return '..${mac.substring(mac.length - 4)}';
  }

  Widget _action(ConnectState state, {required bool keyRejected}) =>
      switch (state) {
        ConnectState.connecting => const TdButton.setup(
          label: 'Connecting…',
          icon: TdIcons.loader,
          disabled: true,
        ),
        ConnectState.authenticating => const TdButton.setup(
          label: 'Checking…',
          icon: TdIcons.loader,
          disabled: true,
        ),
        ConnectState.retrying => const TdButton.setup(
          label: 'Retrying…',
          icon: TdIcons.loader,
          disabled: true,
        ),
        ConnectState.failed when keyRejected => TdButton.setup(
          label: SetupCopy.enterKeyAgain,
          icon: TdIcons.key,
          onPressed: () => unawaited(controller.enterKeyAgain()),
        ),
        ConnectState.failed => TdButton.setup(
          label: 'Retry',
          icon: TdIcons.refreshCw,
          onPressed: () => unawaited(controller.retry()),
        ),
        ConnectState.connected => TdButton.setup(
          label: 'Continue',
          icon: TdIcons.arrowRight,
          onPressed: () => Get.toNamed(SetupWizard.after(Routes.setupConnect)),
        ),
      };
}

class _ConnectBody extends StatelessWidget {
  const _ConnectBody({
    required this.state,
    required this.strapLabel,
    required this.battery,
    required this.failureMessage,
    required this.keyRejected,
  });

  final ConnectState state;
  final String strapLabel;
  final int? battery;
  final String? failureMessage;

  /// The link opened and the strap refused the saved key.
  final bool keyRejected;

  @override
  Widget build(BuildContext context) {
    final failed = state == ConnectState.failed;
    final connected = state == ConnectState.connected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp12,
      children: [
        if (!failed)
          SetupHero(
            height: 160,
            icon: switch (state) {
              ConnectState.authenticating => TdIcons.key,
              ConnectState.retrying => TdIcons.link,
              ConnectState.connecting ||
              ConnectState.connected => TdIcons.watch,
              ConnectState.failed => TdIcons.watch,
            },
            discTop: 38,
            rings: connected ? const [] : SetupHero.connectRings,
            haloOpacity: connected ? 0.35 : null,
          ),
        if (failed)
          SetupBanner(
            icon: TdIcons.circleAlert,
            title: keyRejected
                ? SetupCopy.keyRejectedTitle
                : SetupCopy.connectFailedTitle,
            subtitle: keyRejected
                ? SetupCopy.keyRejected
                : failureMessage ?? '',
          ),
        if (!failed)
          _StrapCard(
            label: strapLabel,
            battery: battery,
            caption: switch (state) {
              ConnectState.connecting => 'Handshaking with the strap.',
              ConnectState.authenticating => 'Verifying the 32-character key.',
              ConnectState.retrying => 'Attempt 2 of 2.',
              ConnectState.connected =>
                battery == null ? null : '$battery% battery.',
              ConnectState.failed => null,
            },
          ),
        _Checklist(state: state, keyRejected: keyRejected),
        const Spacer(),
        if (failed && !keyRejected) const SetupNote('keep it close'),
        if (connected) const SetupNote('ready to sync'),
      ],
    );
  }
}

class _StrapCard extends StatelessWidget {
  const _StrapCard({
    required this.label,
    required this.battery,
    required this.caption,
  });

  final String label;
  final int? battery;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          Row(
            spacing: TdSize.sp10,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rLg),
                ),
                child: Icon(TdIcons.watch, size: 18, color: colors.acx),
              ),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    height: 19 / TdSize.fsBodyLg,
                    color: colors.ink,
                  ),
                ),
              ),
              if (battery != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: TdSize.sp6,
                    horizontal: TdSize.sp12,
                  ),
                  decoration: BoxDecoration(
                    color: colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Text(
                    '$battery%',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      height: 15 / TdSize.fsSm,
                      color: colors.ink,
                    ),
                  ),
                ),
            ],
          ),
          if (caption != null)
            Text(
              caption!,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                height: 15 / TdSize.fsSm,
                color: colors.mut,
              ),
            ),
        ],
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.state, required this.keyRejected});

  final ConnectState state;
  final bool keyRejected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    // In the retry frame the first attempt already failed; OpenPencil still spins
    // the Connecting row while the retry opens the link.
    final connectingDone =
        keyRejected ||
        state == ConnectState.authenticating ||
        state == ConnectState.connected;
    final connectingSpinning =
        state == ConnectState.connecting || state == ConnectState.retrying;
    final authenticatingDone = state == ConnectState.connected;
    final authenticatingSpinning = state == ConnectState.authenticating;
    final connectedDone = state == ConnectState.connected;
    // Only a rejected key names the step that failed.
    final pendingLabel = state == ConnectState.failed && !keyRejected
        ? SetupCopy.stepNotFinished
        : SetupCopy.stepNotStarted;
    Widget row(String label, _CheckProgress progress) => Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '$label, ${switch (progress) {
            _CheckProgress.done => SetupCopy.stepDone,
            _CheckProgress.spinning => SetupCopy.stepInProgress,
            _CheckProgress.failed => SetupCopy.stepFailed,
            _CheckProgress.pending => pendingLabel,
          }}',
      child: Row(
        spacing: TdSize.sp12,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: switch (progress) {
              _CheckProgress.done => Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.ac,
                ),
                child: Icon(TdIcons.check, size: 14, color: colors.onac),
              ),
              _CheckProgress.spinning => Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.well,
                ),
                child: Icon(TdIcons.loader, size: 12, color: colors.acx),
              ),
              _CheckProgress.failed => Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.ink,
                ),
                child: Icon(TdIcons.x, size: 14, color: colors.card),
              ),
              _CheckProgress.pending => Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.df),
                ),
              ),
            },
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: progress == _CheckProgress.done
                      ? TdWeight.fwBold
                      : TdWeight.fwMedium,
                  height: 20 / TdSize.fsTitleSm,
                  color: switch (progress) {
                    _CheckProgress.done || _CheckProgress.failed => colors.ink,
                    _CheckProgress.spinning ||
                    _CheckProgress.pending => colors.mut,
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp12,
        children: [
          row(
            'Connecting',
            connectingDone
                ? _CheckProgress.done
                : connectingSpinning
                ? _CheckProgress.spinning
                : _CheckProgress.pending,
          ),
          row(
            'Authenticating',
            keyRejected
                ? _CheckProgress.failed
                : authenticatingDone
                ? _CheckProgress.done
                : authenticatingSpinning
                ? _CheckProgress.spinning
                : _CheckProgress.pending,
          ),
          row(
            'Connected',
            connectedDone ? _CheckProgress.done : _CheckProgress.pending,
          ),
        ],
      ),
    );
  }
}

enum _CheckProgress { done, spinning, failed, pending }
