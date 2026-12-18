// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_copy.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_hero.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_nights.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_settings.dart';

/// Strap › Upload queue: the parts waiting on the phone, the send that is
/// running and what stopped it.
class UploadQueueView extends GetView<UploadQueueController> {
  const UploadQueueView({super.key});

  static const Set<UploadQueueState> _offTone = {
    UploadQueueState.blocked,
    UploadQueueState.failed,
    UploadQueueState.offline,
    UploadQueueState.wifiOnly,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final rows = controller.rows;
      final note = _note(state);
      return DayTone(
        state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              const StrapHeader(title: UploadQueueCopy.title),
              ?_banner(state),
              ?_blockedBanner(state),
              UploadQueueHero(controller: controller, state: state),
              if (state == UploadQueueState.loading)
                const UploadQueueNightsLoading()
              else if (rows.isNotEmpty)
                UploadQueueNights(
                  rows: rows,
                  inSend: state == UploadQueueState.uploading,
                ),
              ?_action(state),
              ..._settings(state),
              const Spacer(),
              if (note != null)
                Center(child: TdHandNote(note, size: TdHandNoteSize.h2)),
              if (state == UploadQueueState.sent ||
                  (state == UploadQueueState.blocked &&
                      controller.sentNights.value != null))
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.dismissSent,
                  child: TdToast(
                    icon: TdIcons.check,
                    label: UploadQueueCopy.uploaded(
                      controller.sentNights.value ?? 0,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget? _banner(UploadQueueState state) => switch (state) {
    UploadQueueState.failed => TdBanner(
      icon: TdIcons.cloudOff,
      title: UploadQueueCopy.failedTitle,
      subtitle: controller.pendingParts > 0
          ? UploadQueueCopy.cloudRejected(
              controller.failedCount,
              controller.pendingParts,
            )
          : UploadQueueCopy.cloudRejectedPlain,
      actionLabel: UploadQueueCopy.retry,
      onAction: () => unawaited(controller.uploadNow()),
    ),
    UploadQueueState.offline => TdBanner(
      icon: TdIcons.wifiOff,
      title: UploadQueueCopy.offlineTitle,
      subtitle: UploadQueueCopy.offlineSub,
      actionLabel: UploadQueueCopy.retry,
      onAction: () => unawaited(controller.uploadNow()),
    ),
    UploadQueueState.wifiOnly => TdBanner(
      icon: TdIcons.wifi,
      title: UploadQueueCopy.waitingForWifiTitle,
      subtitle: UploadQueueCopy.waitingForWifiSub,
      actionLabel: UploadQueueCopy.useData,
      onAction: () => unawaited(controller.uploadOnMobileData()),
    ),
    _ => null,
  };

  /// The notice for uploads the cloud or the account refused: how many, how
  /// big, why, and that a fresh sync is the way on. It has no action: the
  /// kept bytes are neither deleted nor sent again.
  Widget? _blockedBanner(UploadQueueState state) =>
      controller.hasBlocked && state != UploadQueueState.loading
      ? TdBanner(
          icon: TdIcons.shieldAlert,
          title: UploadQueueCopy.blockedTitle(controller.blockedParts),
          subtitle: UploadQueueCopy.blockedSub(
            controller.blockedCode,
            controller.blockedBytes,
          ),
        )
      : null;

  Widget? _action(UploadQueueState state) => switch (state) {
    UploadQueueState.threeWaiting => TdButton(
      label: UploadQueueCopy.uploadNow,
      icon: TdIcons.upload,
      onPressed: () => unawaited(controller.uploadNow()),
    ),
    UploadQueueState.failed => TdButton(
      label: UploadQueueCopy.retryUpload,
      icon: TdIcons.refreshCw,
      onPressed: () => unawaited(controller.uploadNow()),
    ),
    UploadQueueState.wifiOnly => TdButton(
      label: UploadQueueCopy.useMobileDataOnce,
      icon: TdIcons.smartphone,
      kind: ButtonKind.secondary,
      onPressed: () => unawaited(controller.uploadOnMobileData()),
    ),
    UploadQueueState.offline => const TdButton(
      label: UploadQueueCopy.uploadNow,
      icon: TdIcons.upload,
      disabled: true,
    ),
    _ => null,
  };

  List<Widget> _settings(UploadQueueState state) {
    final wifi = controller.wifiOnly;
    final afterSync = controller.uploadAfterSync;
    final onList =
        state == UploadQueueState.blocked ||
        state == UploadQueueState.empty ||
        state == UploadQueueState.threeWaiting ||
        state == UploadQueueState.wifiOnly;
    return [
      if (onList)
        UploadQueueSetting(
          icon: TdIcons.wifi,
          title: UploadQueueCopy.wifiOnlyTitle,
          sub: UploadQueueCopy.wifiOnlySub,
          value: wifi,
          onChanged: (next) => unawaited(controller.setWifiOnly(next)),
        ),
      if (state == UploadQueueState.empty || state == UploadQueueState.blocked)
        UploadQueueSetting(
          icon: TdIcons.refreshCw,
          title: UploadQueueCopy.afterSyncTitle,
          sub: UploadQueueCopy.afterSyncSub,
          value: afterSync,
          onChanged: (next) => unawaited(controller.setUploadAfterSync(next)),
        ),
    ];
  }

  String? _note(UploadQueueState state) => switch (state) {
    UploadQueueState.blocked => UploadQueueCopy.noteBlocked,
    UploadQueueState.empty => UploadQueueCopy.noteEmpty,
    UploadQueueState.failed => UploadQueueCopy.noteFailed,
    UploadQueueState.loading => UploadQueueCopy.noteLoading,
    UploadQueueState.offline => UploadQueueCopy.noteOffline,
    UploadQueueState.threeWaiting => UploadQueueCopy.noteWaiting,
    UploadQueueState.uploading =>
      controller.almostThere ? UploadQueueCopy.noteUploading : null,
    UploadQueueState.wifiOnly => UploadQueueCopy.noteWifiOnly,
    UploadQueueState.sent => null,
  };
}
