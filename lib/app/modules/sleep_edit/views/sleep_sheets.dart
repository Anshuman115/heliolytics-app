// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_edit_copy.dart';

String _failureLine(String? message, String fallback) =>
    message == null || message.isEmpty ? fallback : message;

/// The card every Sleep sheet sits on: the grab bar, the caption, the title,
/// the night's times, the effect rows and the button pair.
class SleepSheet extends StatelessWidget {
  const SleepSheet({super.key, required this.children, this.minHeight});

  /// How far the ink wash dims the page a sheet sits on.
  static const double scrimAlpha = 0.46;

  final List<Widget> children;

  /// The drawn height of a sheet whose last rows sit above the card's bottom.
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      height: minHeight,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp12,
        TdSize.sp20,
        TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const Center(child: TdGrabHandle()),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// The caption and the question at the top of a Sleep sheet.
class SleepSheetTitle extends StatelessWidget {
  const SleepSheetTitle({
    super.key,
    required this.caption,
    required this.title,
  });

  final String caption;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp10,
      children: [
        Text(
          caption,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            letterSpacing: TdSize.lsCaps,
            height: 14 / TdSize.fsCaption,
            color: colors.mut,
          ),
        ),
        Text(
          title,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsH3,
            fontWeight: TdWeight.fwBold,
            height: 28 / TdSize.fsH3,
            color: colors.ink,
          ),
        ),
      ],
    );
  }
}

/// The moon and the session's date and times.
class SleepSheetLine extends StatelessWidget {
  const SleepSheetLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 18,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.moon, size: 18, color: colors.acx),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                height: 18 / TdSize.fsBody,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One effect of the sheet's action: an accent icon and its line.
class SleepSheetEffect extends StatelessWidget {
  const SleepSheetEffect({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 17,
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Icon(icon, size: 16, color: colors.acx),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              height: 17 / TdSize.fsLabel,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

/// The two buttons at the foot of a Sleep sheet.
class SleepSheetButtons extends StatelessWidget {
  const SleepSheetButtons({
    super.key,
    required this.confirmLabel,
    required this.confirmIcon,
    required this.onCancel,
    required this.onConfirm,
    this.cancelDisabled = false,
    this.confirmDisabled = false,
  });

  final String confirmLabel;
  final IconData confirmIcon;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// Draws the cancel button disabled, for a write that must not be left.
  final bool cancelDisabled;

  /// Draws the confirm button disabled while its write runs.
  final bool confirmDisabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: SleepEditCopy.cancel,
            kind: ButtonKind.secondary,
            disabled: cancelDisabled,
            onPressed: onCancel,
          ),
        ),
        Expanded(
          child: TdButton(
            label: confirmLabel,
            icon: confirmIcon,
            disabled: confirmDisabled,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

/// Delete sleep: the confirm sheet, and its failed save.
class DeleteSleepSheet extends StatelessWidget {
  const DeleteSleepSheet({super.key, required this.controller});

  /// The sheet keeps the drawn height when the effects give way to the
  /// failure banner.
  static const double failedHeight = 332;

  final DeleteSleepController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. The reads here redraw it when the delete fails.
  Widget _sheet(BuildContext context) {
    final colors = context.td;
    final failed = controller.pageState == DeleteSleepState.deleteFailed;
    return SleepSheet(
      minHeight: failed ? failedHeight : null,
      children: [
        const SleepSheetTitle(
          caption: SleepEditCopy.deleteSleep,
          title: SleepEditCopy.deleteTitle,
        ),
        SleepSheetLine(
          label: SleepEditCopy.sheetLine(
            controller.title,
            controller.startedAt,
            controller.endedAt,
            SleepEditCopy.duration(controller.sleptMins),
          ),
        ),
        if (failed)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: SleepEditCopy.couldNotDelete,
            subtitle: _failureLine(
              controller.deleteError.value?.message,
              SleepEditCopy.noCloudNothingChanged,
            ),
            size: TdBannerSize.problem,
            tone: TdBannerTone.accent,
            radius: TdSize.r22,
            actionColor: colors.ac,
          ),
        if (!failed)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp6,
            children: [
              const SleepSheetEffect(
                icon: TdIcons.x,
                label: SleepEditCopy.leavesTotals,
              ),
              const SleepSheetEffect(
                icon: TdIcons.heartPulse,
                label: SleepEditCopy.heartRateStays,
              ),
              SleepSheetEffect(
                icon: TdIcons.history,
                label: SleepEditCopy.restoreForDays(
                  DeleteSleepController.restoreHoldDays,
                ),
              ),
            ],
          ),
        SleepSheetButtons(
          confirmLabel: failed ? SleepEditCopy.tryAgain : SleepEditCopy.delete,
          confirmIcon: failed ? TdIcons.refreshCw : TdIcons.trash2,
          onCancel: Get.back<void>,
          onConfirm: controller.delete,
        ),
      ],
    );
  }
}

/// The restore sheet of a row in the Deleted sleep list.
class RestoreSleepSheet extends StatelessWidget {
  const RestoreSleepSheet({super.key, required this.controller});

  final DeleteSleepController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. The reads here rebuild it while a restore runs and
  /// when one fails.
  Widget _sheet(BuildContext context) {
    final colors = context.td;
    final item = controller.selected.value;
    if (item == null) return const SizedBox.shrink();
    final day = SleepEditCopy.rowDay(item.dayKey, item.nap);
    final score = item.score;
    final failed = controller.restoreFailed.value;
    final restoring = controller.restoring.value;
    return SleepSheet(
      children: [
        const SleepSheetTitle(
          caption: SleepEditCopy.restoreSleep,
          title: SleepEditCopy.restoreTitle,
        ),
        SleepSheetLine(
          label: SleepEditCopy.sheetLine(day, item.start, item.end),
        ),
        if (failed)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: SleepEditCopy.couldNotRestore,
            subtitle: _failureLine(
              controller.restoreError.value?.message,
              SleepEditCopy.nothingChanged,
            ),
            actionLabel: SleepEditCopy.retry,
            onAction: controller.restore,
            size: TdBannerSize.problem,
            tone: TdBannerTone.accent,
            radius: TdSize.r22,
            actionColor: colors.ac,
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp6,
            children: [
              const SleepSheetEffect(
                icon: TdIcons.check,
                label: SleepEditCopy.countsInTotals,
              ),
              // The server sends no score for a nap, so the sheet leaves the
              // score effect out rather than showing a made up number.
              if (score != null)
                SleepSheetEffect(
                  icon: TdIcons.gauge,
                  label: SleepEditCopy.scoreBack(score),
                ),
            ],
          ),
        SleepSheetButtons(
          confirmLabel: SleepEditCopy.restore,
          confirmIcon: TdIcons.rotateCcw,
          onCancel: controller.closeRestore,
          onConfirm: controller.restore,
          cancelDisabled: restoring,
          confirmDisabled: restoring,
        ),
      ],
    );
  }
}
