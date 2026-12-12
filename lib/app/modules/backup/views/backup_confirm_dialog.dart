// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';

/// The restore confirm over the copy list.
class BackupConfirmDialog extends StatelessWidget {
  const BackupConfirmDialog({super.key, required this.controller});

  final BackupController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.cancelRestore,
            child: Container(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Center(
          child: Container(
            width: 312,
            constraints: const BoxConstraints(minHeight: 262),
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp22,
              TdSize.sp22,
              TdSize.sp22,
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                Text(
                  BackupCopy.restoreTitleFor(
                    controller.pendingRestore.value?.dayKey,
                  ),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsHand,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -0.6,
                    height: 31 / TdSize.fsHand,
                  ),
                ),
                Text(
                  BackupCopy.restoreBody,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                if (controller.uploadError != null)
                  Text(
                    BackupCopy.failureReason(
                      controller.uploadError is CapabilityUnavailable
                          ? BackupFailure.unavailable
                          : BackupFailure.network,
                    ),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.acx,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                TdButton(
                  label: BackupCopy.restore,
                  disabled: controller.uploading.value,
                  onPressed: controller.confirmRestore,
                ),
                TdButton(
                  label: BackupCopy.cancel,
                  kind: ButtonKind.secondary,
                  disabled: controller.uploading.value,
                  onPressed: controller.cancelRestore,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
