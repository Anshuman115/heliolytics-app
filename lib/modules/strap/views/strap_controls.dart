// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/routes/app_routes.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toast.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';

/// Opens the key page and reads the key's state again on return.
Future<void> _openAuthKey(StrapController controller) async {
  await Get.toNamed<void>(Routes.authKey);
  await controller.refreshIdentity();
}

/// The accent button under the hero: sync, connect, or the busy state.
class StrapPrimaryControl extends StatelessWidget {
  const StrapPrimaryControl({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final busy =
        state == StrapPageState.connecting ||
        state == StrapPageState.syncing ||
        state == StrapPageState.preparing;
    if (busy) {
      return TdButton(
        label: StrapCopy.primary(state),
        icon: TdIcons.refreshCw,
        kind: ButtonKind.secondary,
        disabled: true,
        height: controller.kindsHero || state == StrapPageState.preparing
            ? 56
            : 46,
      );
    }
    return TdButton(
      label: switch (state) {
        StrapPageState.permissionMissing when controller.nearbyBlocked =>
          StrapCopy.openSettings,
        StrapPageState.keyRequired when controller.keyRejected =>
          StrapCopy.enterKeyAgain,
        _ => StrapCopy.primary(state),
      },
      icon: switch (state) {
        StrapPageState.disconnected ||
        StrapPageState.bluetoothOff ||
        StrapPageState.permissionMissing => TdIcons.bluetooth,
        StrapPageState.keyRequired => TdIcons.keyRound,
        StrapPageState.signedOut => TdIcons.logIn,
        _ => TdIcons.refreshCw,
      },
      height: 56,
      onPressed: switch (state) {
        StrapPageState.bluetoothOff => controller.turnBluetoothOn,
        StrapPageState.permissionMissing => controller.allowNearby,
        StrapPageState.keyRequired => () => _openAuthKey(controller),
        StrapPageState.signedOut => () => Get.toNamed<void>(Routes.server),
        StrapPageState.settingsFailed => controller.readAgain,
        _ => controller.syncNow,
      },
    );
  }
}

/// Upload and Scan, dimmed while the link is busy.
class StrapActionRow extends StatelessWidget {
  const StrapActionRow({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final busy =
        controller.state == StrapPageState.connecting ||
        controller.state == StrapPageState.syncing ||
        controller.state == StrapPageState.preparing;
    final buttons = [
      TdButton(
        label: StrapCopy.upload,
        icon: TdIcons.upload,
        kind: ButtonKind.secondary,
        disabled: busy,
        height: 50,
        // Signed out, the server would only refuse the bytes again.
        onPressed:
            controller.hasPendingUpload &&
                controller.state != StrapPageState.signedOut
            ? controller.retryUpload
            : null,
      ),
      TdButton(
        label: StrapCopy.scan,
        icon: TdIcons.search,
        kind: ButtonKind.secondary,
        disabled: busy,
        height: 50,
        onPressed: () => Get.toNamed<void>(SetupWizard.first),
      ),
    ];
    final stacked = tdStackedText(context);
    return Obx(() {
      final refusal = controller.refusal.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          if (stacked)
            ...buttons
          else
            Row(
              spacing: TdSize.sp8,
              children: [for (final button in buttons) Expanded(child: button)],
            ),
          if (refusal != null)
            Text(
              refusal,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.td.mut, fontSize: TdSize.fsXs),
            ),
        ],
      );
    });
  }
}

/// Read again and Find device.
class StrapSecondaryRow extends StatelessWidget {
  const StrapSecondaryRow({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final finding = controller.finding.value;
      final failure = switch (controller.findFailure.value) {
        FindDeviceFailure.startFailed => StrapCopy.findStartFailed,
        FindDeviceFailure.stopFailed => StrapCopy.findStopFailed,
        FindDeviceFailure.notSupported => StrapCopy.findNotSupported,
        null => null,
      };
      final buttons = [
        TdButton(
          label: controller.healthState.phase == StrapHealthConfigPhase.loading
              ? StrapCopy.reading
              : controller.justRead.value
              ? StrapCopy.readDone
              : StrapCopy.readAgain,
          icon: controller.justRead.value ? TdIcons.check : TdIcons.rotateCw,
          kind: ButtonKind.secondary,
          height: 46,
          onPressed: controller.settingsLocked ? null : controller.readAgain,
        ),
        TdButton(
          label: finding ? StrapCopy.stopFinding : StrapCopy.findDevice,
          icon: TdIcons.zap,
          kind: ButtonKind.secondary,
          height: 46,
          onPressed: controller.findDevice,
        ),
      ];
      return Column(
        spacing: TdSize.sp8,
        children: [
          // Side by side, enlarged labels would be cut.
          if (tdLargeText(context))
            ...buttons
          else
            Row(
              spacing: TdSize.sp8,
              children: [for (final button in buttons) Expanded(child: button)],
            ),
          if (failure != null)
            Text(
              failure,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.td.mut, fontSize: TdSize.fsXs),
            ),
        ],
      );
    });
  }
}

/// The strap control entries: three rows of quiet pills.
class StrapEntryChips extends StatelessWidget {
  const StrapEntryChips({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    // While a sync runs OpenPencil moves the sync entry into the battery card.
    final syncEntry = controller.state == StrapPageState.syncing
        ? null
        : StrapCopy.syncEntry(controller.state);
    // OpenPencil draws the failure frames with the two control rows only.
    final controlsOnly = StrapCopy.isSyncFailure(controller.state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _row([
          (StrapCopy.batteryEntry, Routes.strapBattery),
          (StrapCopy.wearEntry, Routes.strapWear),
          (StrapCopy.queueEntry, Routes.uploadQueue),
          (StrapCopy.manageEntry, Routes.manageStrap),
        ]),
        // The alarms are read on their own page, after this one was drawn.
        Obx(
          () => _row([
            (StrapCopy.alarmsSummary(controller.alarmList), Routes.strapAlarms),
            (StrapCopy.phoneAlertsEntry, Routes.bandAlerts),
            (StrapCopy.hrAlertsEntry, Routes.strapHrAlerts),
            (StrapCopy.offBodyEntry, Routes.strapOffBody),
            (StrapCopy.actionsEntry, Routes.strapActions),
          ]),
        ),
        if (!controlsOnly)
          _row([
            if (syncEntry != null) (syncEntry, Routes.syncKinds),
            (StrapCopy.wakeBuzzEntry, Routes.sleepWakeBuzz),
          ]),
      ],
    );
  }

  /// One row of entries, each with the page it opens. A finger-high tap area
  /// surrounds each pill, and its room parts the rows.
  Widget _row(List<(String, String)> entries) {
    return Wrap(
      spacing: TdSize.sp6,
      children: [
        for (final (label, route) in entries)
          TdTap(
            onTap: () async {
              await Get.toNamed<void>(route);
              await controller.refreshIdentity();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: TdTap.minReach,
                minHeight: TdTap.minReach,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: TdPill(label: label, tone: PillTone.well),
              ),
            ),
          ),
      ],
    );
  }
}

/// The problem strip above the hero; null for the states OpenPencil gives none.
class StrapNotice {
  const StrapNotice._();

  static Widget? of(StrapController controller) => switch (controller.state) {
    StrapPageState.disconnected when controller.outOfRange => TdBanner(
      icon: TdIcons.bluetooth,
      title: StrapCopy.strapDisconnected,
      subtitle: StrapCopy.outOfRange,
      actionLabel: StrapCopy.retry,
      onAction: controller.syncNow,
    ),
    StrapPageState.bluetoothOff => const TdBanner(
      icon: TdIcons.bluetooth,
      title: StrapCopy.bluetoothOffTitle,
      subtitle: StrapCopy.bluetoothOffSubline,
    ),
    StrapPageState.permissionMissing => const TdBanner(
      icon: TdIcons.bluetooth,
      title: StrapCopy.permissionTitle,
      subtitle: StrapCopy.permissionSubline,
    ),
    StrapPageState.syncError => TdBanner(
      icon: TdIcons.refreshCw,
      title: StrapCopy.syncStopped,
      subtitle: StrapCopy.cloudRejectedAt(controller.failureProgressPct),
      actionLabel: StrapCopy.retry,
      onAction: controller.syncNow,
    ),
    StrapPageState.statusUnavailable => TdBanner(
      icon: TdIcons.wifiOff,
      title: StrapCopy.statusUnavailable,
      subtitle: StrapCopy.couldNotReadStrap,
      actionLabel: StrapCopy.retry,
      onAction: controller.retryStatus,
    ),
    StrapPageState.signedOut => const TdBanner(
      icon: TdIcons.cloudOff,
      title: StrapCopy.signedOut,
      subtitle: StrapCopy.signInToSend,
    ),
    StrapPageState.keyRequired when controller.keyRejected => const TdBanner(
      icon: TdIcons.keyRound,
      title: StrapCopy.authKeyRejected,
      subtitle: StrapCopy.strapRefusedKey,
    ),
    StrapPageState.keyRequired => TdBanner(
      icon: TdIcons.keyRound,
      title: StrapCopy.authKeyRequired,
      subtitle: StrapCopy.keyUnlocksSync,
      actionLabel: StrapCopy.add,
      onAction: () => _openAuthKey(controller),
    ),
    StrapPageState.linkDropped => TdBanner(
      icon: TdIcons.bluetoothOff,
      title: StrapCopy.syncStoppedTitle,
      subtitle: StrapCopy.linkDroppedAt(controller.kinds),
      actionLabel: StrapCopy.retry,
      onAction: controller.syncNow,
    ),
    StrapPageState.uploadWaiting => TdBanner(
      icon: TdIcons.cloudOff,
      title: controller.uploadWaitsForWifi
          ? StrapCopy.waitingForWifiTitle
          : StrapCopy.uploadWaitingTitle,
      subtitle: StrapCopy.uploadWaitingLine(
        controller.kinds,
        offline: controller.uploadOffline,
      ),
    ),
    StrapPageState.syncInterrupted => const _FailureNotice(
      icon: TdIcons.bluetoothOff,
      title: StrapCopy.syncInterruptedTitle,
      subtitle: StrapCopy.strapLostDuringSync,
    ),
    StrapPageState.syncFailed => const _FailureNotice(
      icon: TdIcons.refreshCw,
      title: StrapCopy.syncFailedTitle,
      subtitle: StrapCopy.exportDidNotFinish,
    ),
    StrapPageState.settingsFailed => const _FailureNotice(
      icon: TdIcons.heartPulse,
      title: StrapCopy.strapSettingsError,
      subtitle: StrapCopy.couldNotReadSettingsLine,
    ),
    StrapPageState.strapBusy => _FailureNotice(
      icon: TdIcons.bluetooth,
      title: StrapCopy.strapUnavailable,
      subtitle: StrapCopy.busyLine(controller.busyHeldBy),
    ),
    _ => null,
  };
}

/// The short strip the sync failure frames draw above the battery card.
class _FailureNotice extends StatelessWidget {
  const _FailureNotice({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => TdBanner(
    icon: icon,
    title: title,
    subtitle: subtitle,
    size: TdBannerSize.notice,
  );
}

/// The upload result OpenPencil draws between the settings card and the buttons.
class StrapUploadToast {
  const StrapUploadToast._();

  static Widget? of(StrapController controller) => switch (controller.state) {
    StrapPageState.uploadComplete when !controller.kindsHero => const TdToast(
      icon: TdIcons.check,
      label: StrapCopy.uploadComplete,
      size: TdToastSize.compact,
    ),
    // Bytes found waiting after a restart: nothing says a send failed.
    StrapPageState.uploadFailed when controller.lastFailure == null =>
      const TdToast(
        icon: TdIcons.upload,
        label: StrapCopy.uploadWaitingTitle,
        size: TdToastSize.compact,
      ),
    StrapPageState.uploadFailed => TdToast(
      icon: TdIcons.triangleAlert,
      label: StrapCopy.uploadToast(
        controller.failureType,
        offline: controller.uploadOffline,
      ),
      size: TdToastSize.compact,
    ),
    _ => null,
  };
}

/// The handwritten line at the bottom of the page.
class StrapFooterNote extends StatelessWidget {
  const StrapFooterNote({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final note = StrapCopy.note(
      controller.state,
      progress: controller.syncProgressPct,
      kind: controller.syncKind ?? controller.kinds.current,
      kinds: controller.kindsHero,
      snapshot: controller.kinds,
      outOfRange: controller.outOfRange,
      uploading: controller.uploading,
      pendingUpload: controller.hasPendingUpload,
      failure: controller.failureType,
    );
    if (note == null) return const SizedBox.shrink();
    return Center(child: TdHandNote(note, size: TdHandNoteSize.h2));
  }
}

/// The one-line explanation under the note.
class StrapFinePrint extends StatelessWidget {
  const StrapFinePrint({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      StrapCopy.reReads,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}
