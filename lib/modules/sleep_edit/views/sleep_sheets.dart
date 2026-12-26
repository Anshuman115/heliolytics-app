// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';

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
      constraints: BoxConstraints(minHeight: minHeight ?? 0),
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
        child: SingleChildScrollView(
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 18),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.moon, size: 18, color: colors.acx),
          Expanded(
            child: Text(
              label,
              maxLines: tdLargeText(context) ? 3 : 1,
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 17),
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Icon(icon, size: 16, color: colors.acx),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                height: 17 / TdSize.fsLabel,
                color: colors.mut,
              ),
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
  });

  final String confirmLabel;
  final IconData confirmIcon;

  /// Null while a write runs that must not be left.
  final VoidCallback? onCancel;

  /// Null while the confirm button's work runs; pass [TdIcons.loader] then.
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: SleepEditCopy.cancel,
            kind: ButtonKind.secondary,
            onPressed: onCancel,
          ),
        ),
        Expanded(
          child: TdButton(
            label: confirmLabel,
            icon: confirmIcon,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

/// Delete sleep: the confirm sheet, and its failed save.
class DeleteSleepSheet extends StatelessWidget {
  const DeleteSleepSheet({
    super.key,
    required this.controller,
    required this.onDelete,
  });

  final VoidCallback onDelete;

  /// The sheet keeps the drawn height when the effects give way to the
  /// failure banner.
  static const double failedHeight = 332;

  final DeleteSleepController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. The reads here redraw it when the night arrives,
  /// while the delete runs and when it fails.
  Widget _sheet(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final failed = state == DeleteSleepState.deleteFailed;
    final loading = state == DeleteSleepState.loading;
    final unread = state == DeleteSleepState.error;
    final deleting = controller.deleting.value;
    const title = SleepSheetTitle(
      caption: SleepEditCopy.deleteSleep,
      title: SleepEditCopy.deleteTitle,
    );
    if (loading || unread) {
      return SleepSheet(
        children: [
          title,
          if (loading)
            const TdSkeleton(height: 66, radius: TdSize.rButton)
          else
            const TdBanner(
              icon: TdIcons.cloudOff,
              title: SleepEditCopy.couldNotLoad,
              subtitle: SleepEditCopy.nightDidNotArrive,
              size: TdBannerSize.problem,
              tone: TdBannerTone.accent,
              radius: TdSize.r22,
            ),
          SleepSheetButtons(
            confirmLabel: loading ? SleepEditCopy.delete : SleepEditCopy.retry,
            confirmIcon: loading ? TdIcons.loader : TdIcons.refreshCw,
            onCancel: Get.back<void>,
            onConfirm: loading ? null : controller.load,
          ),
        ],
      );
    }
    return SleepSheet(
      minHeight: failed ? failedHeight : null,
      children: [
        title,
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
            actionColor: colors.acOnInk,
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
          confirmLabel: deleting
              ? SleepEditCopy.deleting
              : failed
              ? SleepEditCopy.tryAgain
              : SleepEditCopy.delete,
          confirmIcon: deleting
              ? TdIcons.loader
              : failed
              ? TdIcons.refreshCw
              : TdIcons.trash2,
          onCancel: deleting ? null : Get.back<void>,
          onConfirm: deleting ? null : onDelete,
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
  Widget build(BuildContext context) => TdSheetContent(
    open: () => controller.selected.value != null,
    builder: _sheet,
  );

  /// The sheet's content. The reads here rebuild it while a restore runs and
  /// when one fails.
  Widget _sheet(BuildContext context) {
    final colors = context.td;
    final item = controller.selected.value!;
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
            actionColor: colors.acOnInk,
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
          confirmLabel: restoring
              ? SleepEditCopy.restoring
              : SleepEditCopy.restore,
          confirmIcon: restoring ? TdIcons.loader : TdIcons.rotateCcw,
          onCancel: restoring ? null : controller.closeRestore,
          onConfirm: restoring ? null : controller.restore,
        ),
      ],
    );
  }
}
