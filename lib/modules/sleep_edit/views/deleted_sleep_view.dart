// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_sheets.dart';

/// Sleep › Deleted sleep: the sessions still inside their seven day hold, the
/// restore sheet and the toast of a restore.
class DeletedSleepView extends GetView<DeleteSleepController> {
  const DeletedSleepView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.pageState;
      final ready =
          state != DeleteSleepState.loading && state != DeleteSleepState.error;
      final last = controller.lastRestored.value;
      // The toast sits outside TdScreen's Scaffold: the Material gives its text the theme's style instead of the debug underline.
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  const TdBackBar(title: SleepEditCopy.deletedSleep),
                  if (state == DeleteSleepState.loading) const _Loading(),
                  if (state == DeleteSleepState.error) _Error(controller),
                  if (ready) ...[
                    _Hero(controller: controller, empty: controller.isEmpty),
                    _ListCard(controller: controller),
                    if (controller.isEmpty)
                      const TdHandNote(SleepEditCopy.nothingToRestore)
                    else
                      const TdHandNote(SleepEditCopy.keptForDays),
                  ],
                ],
              ),
            ),
            TdModalLayer(
              label: SleepEditCopy.restoreTitle,
              onDismiss: null,
              scrim: colors.ink.withValues(alpha: SleepSheet.scrimAlpha),
              child: state == DeleteSleepState.restoreConfirm
                  ? RestoreSleepSheet(controller: controller)
                  : null,
            ),
            if (state == DeleteSleepState.restored)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp16,
                child: TdToast(
                  icon: TdIcons.rotateCcw,
                  label: last == null
                      ? SleepEditCopy.restored
                      : SleepEditCopy.restoredToast(
                          SleepEditCopy.rowDay(last.dayKey, last.nap),
                        ),
                ),
              ),
          ],
        ),
      );
      // Back closes the restore sheet before it leaves the list.
      return TdSheetScope(
        open: state == DeleteSleepState.restoreConfirm,
        onClose: controller.closeRestore,
        child: page,
      );
    });
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.empty});

  final DeleteSleepController controller;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp4,
          TdSize.sp6,
          TdSize.sp4,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp6,
          children: [
            Text(
              '${controller.count}',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsHero,
                fontWeight: TdWeight.fwBold,
                letterSpacing: -3,
                height: 1,
                color: colors.ink,
              ),
            ),
            SizedBox(
              height: 27,
              child: Row(
                spacing: TdSize.sp8,
                children: [
                  Text(
                    empty
                        ? SleepEditCopy.keptThenGone
                        : SleepEditCopy.backWithinDays,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      height: 18 / TdSize.fsBody,
                      color: colors.mut,
                    ),
                  ),
                  TdPill(
                    label: empty ? SleepEditCopy.none : SleepEditCopy.toRestore,
                    tone: PillTone.well,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.controller});

  final DeleteSleepController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final items = controller.items;
    return TdCard(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
      child: items.isEmpty
          ? const _EmptyCard()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  if (index > 0)
                    Container(height: TdSize.rHair, color: colors.line),
                  _DeletedRow(controller: controller, item: items[index]),
                ],
              ],
            ),
    );
  }
}

class _DeletedRow extends StatelessWidget {
  const _DeletedRow({required this.controller, required this.item});

  final DeleteSleepController controller;
  final DeletedSleep item;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final days = controller.daysLeft(item);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp12,
      ),
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp4,
                children: [
                  Text(
                    SleepEditCopy.rowDay(item.dayKey, item.nap),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwSemibold,
                      height: 19 / TdSize.fsBodyLg,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    SleepEditCopy.rowTimes(
                      item.start,
                      item.end,
                      SleepEditCopy.duration(item.durationMin),
                    ),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      height: 15 / TdSize.fsSm,
                      color: colors.mut,
                    ),
                  ),
                  SizedBox(
                    height: 14,
                    child: Row(
                      spacing: TdSize.sp5,
                      children: [
                        for (final left in controller.restoreDots(item))
                          _DayDot(left: left),
                        Text(
                          days == null
                              ? SleepEditCopy.dash
                              : SleepEditCopy.daysLeft(days),
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            height: 14 / TdSize.fsCaption,
                            color: colors.mut,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          TdPill(
            label: SleepEditCopy.restore,
            onTap: () => controller.openRestore(item),
          ),
        ],
      ),
    );
  }
}

/// One of the seven days of the hold: filled while the day is left, hollow
/// once it has gone.
class _DayDot extends StatelessWidget {
  const _DayDot({required this.left});

  final bool left;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: left ? colors.dg : null,
        border: left
            ? null
            : Border.all(color: colors.line, width: TdSize.rBarLg / 2),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp20,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp5,
            children: [
              for (
                var day = 0;
                day < DeleteSleepController.restoreHoldDays;
                day++
              )
                const _DayDot(left: false),
            ],
          ),
          const SizedBox(height: TdSize.sp12),
          Text(
            SleepEditCopy.nothingDeleted,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwSemibold,
              height: 19 / TdSize.fsBodyLg,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          Text(
            SleepEditCopy.waitsHere,
            textAlign: TextAlign.center,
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

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdSkeleton(height: 96, radius: TdSize.rXl),
        TdSkeleton(height: 173, radius: TdSize.rCard),
      ],
    );
  }
}

class _Error extends StatelessWidget {
  const _Error(this.controller);

  final DeleteSleepController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Text(
            SleepEditCopy.couldNotLoad,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              height: 28 / TdSize.fsH3,
              color: colors.ink,
            ),
          ),
          Text(
            SleepEditCopy.timesDidNotArrive,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              height: 17 / TdSize.fsLabel,
              color: colors.mut,
            ),
          ),
          const SizedBox(height: TdSize.sp6),
          TdButton(
            label: SleepEditCopy.retry,
            icon: TdIcons.refreshCw,
            onPressed: controller.load,
          ),
        ],
      ),
    );
  }
}
