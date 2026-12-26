// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_copy.dart';
import 'package:heliolytics/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Setup step 3: allow the Nearby devices permission the scan needs.
class PermissionView extends StatefulWidget {
  const PermissionView({super.key});

  @override
  State<PermissionView> createState() => _PermissionViewState();
}

class _PermissionViewState extends State<PermissionView>
    with WidgetsBindingObserver {
  PermissionController get _controller => Get.find<PermissionController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the settings app re-reads the permission.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.refreshPermission());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.state.value;
      return SetupWizardLayout(
        stepLabel: setupStepLabel(Routes.setupPermission),
        activeSegment: SetupWizard.stepNumber(Routes.setupPermission),
        onBack: () => setupBack(Routes.setupPermission),
        titleLines: switch (state) {
          SetupPermissionState.granted => const ['Nearby', 'allowed'],
          SetupPermissionState.denied => const ['Scan', 'is blocked'],
          SetupPermissionState.ask ||
          SetupPermissionState.requesting => const ['Allow', 'nearby scan'],
        },
        body: _PermissionBody(
          state: state,
          requestFailed: _controller.requestFailed.value,
        ),
        action: SetupCta(
          action: _action(state),
          footer: state == SetupPermissionState.denied
              ? const SetupCaption('Then come back here.')
              : null,
        ),
      );
    });
  }

  Widget _action(SetupPermissionState state) => switch (state) {
    SetupPermissionState.ask => TdButton.setup(
      label: 'Allow',
      icon: TdIcons.check,
      onPressed: () => unawaited(_controller.allow()),
    ),
    SetupPermissionState.requesting => const TdButton.setup(
      label: 'Waiting…',
      icon: TdIcons.loader,
      disabled: true,
    ),
    SetupPermissionState.granted => TdButton.setup(
      label: 'Continue',
      icon: TdIcons.arrowRight,
      onPressed: () => Get.toNamed(SetupWizard.after(Routes.setupPermission)),
    ),
    SetupPermissionState.denied => TdButton.setup(
      label: 'Open Settings',
      icon: TdIcons.settings,
      onPressed: () => unawaited(_controller.openSettings()),
    ),
  };
}

class _PermissionBody extends StatelessWidget {
  const _PermissionBody({required this.state, required this.requestFailed});

  final SetupPermissionState state;
  final bool requestFailed;

  @override
  Widget build(BuildContext context) {
    final granted = state == SetupPermissionState.granted;
    final denied = state == SetupPermissionState.denied;
    final requesting = state == SetupPermissionState.requesting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp12,
      children: [
        SetupHero(
          height: 180,
          icon: TdIcons.radar,
          discTop: 48,
          rings: granted ? const [] : SetupHero.radarRings,
          haloOpacity: granted ? 0.35 : null,
        ),
        if (requestFailed)
          const SetupBanner(
            icon: TdIcons.circleAlert,
            title: SetupCopy.permissionAskFailedTitle,
            subtitle: SetupCopy.permissionAskFailed,
          )
        else if (!denied)
          _Subtitle(state: state),
        if (denied)
          const SetupBanner(
            icon: TdIcons.ban,
            title: 'Permission is off',
            subtitle: 'Scan stays blocked.',
          ),
        SetupStatusCard(
          label: SetupCopy.nearbyDevices,
          value: switch (state) {
            SetupPermissionState.ask => 'Needed',
            SetupPermissionState.requesting => 'Asking…',
            SetupPermissionState.granted => 'Granted',
            SetupPermissionState.denied => 'Denied',
          },
          caption: switch (state) {
            SetupPermissionState.ask => 'Only to find the strap.',
            SetupPermissionState.requesting => 'Waiting on Android.',
            SetupPermissionState.granted => 'Ready for the search.',
            SetupPermissionState.denied => 'Changed only in settings.',
          },
          active:
              state == SetupPermissionState.granted ||
              state == SetupPermissionState.requesting,
        ),
        if (requesting) const SetupSkeleton(bars: 2),
        const Spacer(),
        SetupNote(switch (state) {
          SetupPermissionState.ask => "one tap, that's it",
          SetupPermissionState.requesting => 'listening for you',
          SetupPermissionState.granted => 'all clear',
          SetupPermissionState.denied => 'settings fixes this',
        }),
      ],
    );
  }
}

class _Subtitle extends StatelessWidget {
  const _Subtitle({required this.state});

  final SetupPermissionState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      switch (state) {
        SetupPermissionState.ask => SetupCopy.permissionAsk,
        SetupPermissionState.requesting => 'Tap Allow in the dialog.',
        SetupPermissionState.granted => 'The scan can begin.',
        SetupPermissionState.denied => '',
      },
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
