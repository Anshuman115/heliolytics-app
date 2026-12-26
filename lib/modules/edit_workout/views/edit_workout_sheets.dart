// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_copy.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_trim_bar.dart';

/// How far the ink wash dims the page a sheet sits on.
const double editWorkoutScrimAlpha = 0.46;

/// The card every Edit workout sheet sits on: the grab bar, the caption, the
/// title, the content and the button pair.
class EditWorkoutSheet extends StatelessWidget {
  const EditWorkoutSheet({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp22,
        TdSize.sp16,
        TdSize.sp22,
        TdSize.sp18,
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
            spacing: TdSize.sp12,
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

/// The caption row at the top of a sheet: the caps caption and the x or
/// sparkles at the far end.
class EditWorkoutSheetHeader extends StatelessWidget {
  const EditWorkoutSheetHeader({
    super.key,
    required this.caption,
    required this.icon,
    this.onTap,
  });

  final String caption;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      children: [
        Expanded(
          child: Text(
            caption,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
        ),
        TdTap(
          label: icon == TdIcons.x ? EditWorkoutCopy.close : null,
          onTap: onTap,
          child: Icon(icon, size: 16, color: colors.mut),
        ),
      ],
    );
  }
}

/// The 33 px sheet question.
class EditWorkoutSheetTitle extends StatelessWidget {
  const EditWorkoutSheetTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsH2,
        fontWeight: TdWeight.fwBold,
        letterSpacing: -0.8,
        height: 33 / TdSize.fsH2,
        color: context.td.ink,
      ),
    );
  }
}

/// The 62 px failed banner: the accent cloud-off tile, the title over the
/// server message or the offline line, and Retry when a retry can help.
class EditWorkoutFailureBanner extends StatelessWidget {
  const EditWorkoutFailureBanner({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final onRetry = controller.canRetry
        ? () => unawaited(controller.retry())
        : null;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.r15),
            ),
            child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
          ),
          const SizedBox(width: TdSize.sp10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  controller.failureTitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    height: 18 / TdSize.fsBody,
                    color: colors.ink,
                  ),
                ),
                Text(
                  controller.failureLine,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    height: 14 / TdSize.fsCaption,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: TdSize.sp12),
            TdPill(
              label: EditWorkoutCopy.retry,
              size: PillSize.action,
              tone: PillTone.ink,
              fillColor: colors.ink,
              labelColor: colors.bg,
              onTap: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

/// The two well tiles RECORDED and KEEPS, one above the other when a duration
/// does not fit in half the sheet.
class EditWorkoutTrimFacts extends StatelessWidget {
  const EditWorkoutTrimFacts({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) => Obx(_facts);

  Widget _facts() {
    final recordedStart = controller.recordedStart.value;
    final recordedEnd = controller.recordedEnd.value;
    final start = controller.start.value;
    final end = controller.end.value;
    final recorded = EditWorkoutCopy.durationText(recordedStart, recordedEnd);
    final facts = [
      _TrimFact(
        label: EditWorkoutCopy.recorded,
        duration: recorded,
        range: EditWorkoutCopy.rangeText(recordedStart, recordedEnd),
      ),
      _TrimFact(
        label: EditWorkoutCopy.keeps,
        duration: EditWorkoutCopy.durationText(start, end),
        range: EditWorkoutCopy.rangeText(start, end),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // The recorded time is never the shorter one, so a drag does not
        // change the layout under the finger.
        final needed =
            textWidth(context, recorded, _TrimFact.durationStyle) +
            _TrimFact.padding.horizontal;
        return needed > (box.maxWidth - TdSize.sp8) / 2
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp8,
                children: facts,
              )
            : Row(
                spacing: TdSize.sp8,
                children: [for (final fact in facts) Expanded(child: fact)],
              );
      },
    );
  }
}

class _TrimFact extends StatelessWidget {
  const _TrimFact({
    required this.label,
    required this.duration,
    required this.range,
  });

  final String label;
  final String duration;
  final String range;

  static const EdgeInsets padding = EdgeInsets.symmetric(
    vertical: TdSize.sp9,
    horizontal: TdSize.sp12,
  );
  static const TextStyle durationStyle = TextStyle(
    fontFamily: TdFont.fontSans,
    fontFeatures: tdTabularFigures,
    fontSize: TdSize.fsH3,
    fontWeight: TdWeight.fwBold,
    height: 28 / TdSize.fsH3,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: 0.8,
              height: 13 / TdSize.fsXs,
              color: colors.mut,
            ),
          ),
          Text(duration, style: durationStyle.copyWith(color: colors.ink)),
          Text(
            range,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontFeatures: tdTabularFigures,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

/// The dim time labels under the bar: two ends, or the add sheet's start,
/// midpoint and end.
class EditWorkoutTimeAxis extends StatelessWidget {
  const EditWorkoutTimeAxis({
    super.key,
    required this.start,
    required this.end,
    this.showMiddle = false,
  });

  final DateTime? start;
  final DateTime? end;
  final bool showMiddle;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      fontFeatures: tdTabularFigures,
      height: 13 / TdSize.fsXs,
      color: colors.dim,
    );
    final from = start;
    final to = end;
    final middle = from != null && to != null && to.isAfter(from)
        ? from.add(
            Duration(milliseconds: to.difference(from).inMilliseconds ~/ 2),
          )
        : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          from == null ? EditWorkoutCopy.dash : EditWorkoutCopy.clock(from),
          style: style,
        ),
        if (showMiddle)
          Text(
            middle == null
                ? EditWorkoutCopy.dash
                : EditWorkoutCopy.clock(middle),
            style: style,
          ),
        Text(
          to == null ? EditWorkoutCopy.dash : EditWorkoutCopy.clock(to),
          style: style,
        ),
      ],
    );
  }
}

/// The trim hint, swapped for the scrub readout while a handle drags.
class EditWorkoutTrimHint extends StatelessWidget {
  const EditWorkoutTrimHint({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _hint(context));

  Widget _hint(BuildContext context) {
    if (controller.dragging.value == null) {
      return Text(
        EditWorkoutCopy.dragHint,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwRegular,
          height: 15 / TdSize.fsSm,
          color: context.td.mut,
        ),
      );
    }
    final colors = context.td;
    final handle = controller.dragging.value;
    final at = handle == EditWorkoutHandle.start
        ? controller.start.value
        : controller.end.value;
    final bpm = controller.activeBpm;
    final zone = controller.activeZone;
    return Wrap(
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (at != null)
          DefaultTextStyle.merge(
            style: const TextStyle(fontFeatures: tdTabularFigures),
            child: TdPill(
              label: EditWorkoutCopy.atText(at),
              icon: TdIcons.scanLine,
              size: PillSize.regular,
            ),
          ),
        if (bpm != null && zone != null)
          Text(
            EditWorkoutCopy.bpmZone(bpm, zone),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontFeatures: tdTabularFigures,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              height: 17 / TdSize.fsLabel,
              color: colors.ink,
            ),
          ),
      ],
    );
  }
}

/// The add sheet's accent minutes chip and the draft's average heart rate.
class EditWorkoutSpanReadout extends StatelessWidget {
  const EditWorkoutSpanReadout({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final avg = controller.draftAvgBpm;
      return Row(
        spacing: TdSize.sp8,
        children: [
          TdPill(
            label: EditWorkoutCopy.minutesText(controller.draftDurationMin),
            icon: TdIcons.timer,
            size: PillSize.regular,
          ),
          if (avg != null)
            Text(
              EditWorkoutCopy.avgText(avg),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                height: 18 / TdSize.fsBody,
                color: context.td.ink,
              ),
            ),
        ],
      );
    });
  }
}

/// The suggested sheet's sport chip and its duration and average heart rate.
class EditWorkoutSuggestionFacts extends StatelessWidget {
  const EditWorkoutSuggestionFacts({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final served = controller.suggestion.value;
    return Row(
      spacing: TdSize.sp8,
      children: [
        TdPill(
          label: controller.sportLabel,
          icon: sportIconFor(
            title: served?.sportName ?? controller.sportLabel,
            sportId: served?.sportId,
          ),
          tone: PillTone.well,
          size: PillSize.regular,
        ),
        Flexible(
          child: Text(
            EditWorkoutCopy.suggestionFacts(
              controller.suggestionDurationMin,
              controller.suggestionAvgBpm,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              height: 17 / TdSize.fsLabel,
              color: context.td.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// The add sheet's Sport and Day rows, each under a hairline.
class EditWorkoutAddRows extends StatelessWidget {
  const EditWorkoutAddRows({super.key, required this.controller});

  final EditWorkoutController controller;

  Future<void> _pickSport(BuildContext context) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _SportPickerSheet(current: controller.sportId.value),
    );
    if (chosen != null) controller.chooseSport(chosen);
  }

  Future<void> _pickDay(BuildContext context) async {
    final today = dayKeyToDate(controller.todayKey);
    final first = today.subtract(const Duration(days: 6));
    DateTime initial;
    try {
      initial = dayKeyToDate(controller.dayKey.value);
    } on FormatException {
      initial = today;
    }
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(today)) initial = today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
    );
    if (picked == null) return;
    controller.chooseDay(dayKeyFor(picked));
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final disabled = controller.saving.value;
      return Column(
        children: [
          _AddRow(
            icon: sportIconFor(
              title: controller.sportLabel,
              sportId: controller.sportId.value,
            ),
            label: EditWorkoutCopy.sport,
            value: controller.sportLabel,
            onTap: disabled ? null : () => unawaited(_pickSport(context)),
          ),
          _AddRow(
            icon: TdIcons.calendar,
            label: EditWorkoutCopy.day,
            value: EditWorkoutCopy.dayLabel(controller.dayKey.value),
            onTap: disabled ? null : () => unawaited(_pickDay(context)),
          ),
        ],
      );
    });
  }
}

class _SportPickerSheet extends StatelessWidget {
  const _SportPickerSheet({required this.current});

  final String current;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SafeArea(
      child: SizedBox(
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp22,
                TdSize.sp18,
                TdSize.sp22,
                TdSize.sp8,
              ),
              child: Text(
                EditWorkoutCopy.sport,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsH3,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: sportCatalog.length,
                itemBuilder: (context, index) {
                  final sport = sportCatalog[index];
                  return TdTap(
                    selected: sport.id == current,
                    onTap: () => Navigator.of(context).pop(sport.id),
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        spacing: TdSize.sp12,
                        children: [
                          Icon(
                            sportIconFor(title: sport.name, sportId: sport.id),
                            size: 20,
                            color: colors.acx,
                          ),
                          Expanded(
                            child: Text(
                              sport.name,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsBodyLg,
                                fontWeight: TdWeight.fwMedium,
                                color: colors.ink,
                              ),
                            ),
                          ),
                          if (sport.id == current)
                            Icon(TdIcons.check, size: 18, color: colors.acx),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddRow extends StatelessWidget {
  const _AddRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 20, color: colors.acx),
            Expanded(
              // The value drops under a label it no longer fits beside.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TdSize.sp12,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwMedium,
                      height: 19 / TdSize.fsBodyLg,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwBold,
                      height: 18 / TdSize.fsBody,
                      color: colors.ink,
                    ),
                  ),
                ],
              ),
            ),
            Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

/// The 153 + 153 button pair at the foot of a sheet.
class _SheetButtons extends StatelessWidget {
  const _SheetButtons({
    required this.controller,
    required this.primaryLabel,
    this.primaryIcon,
    required this.onPrimary,
    required this.onCancel,
    this.cancelLabel = EditWorkoutCopy.cancel,
    this.cancelIcon,
  });

  final EditWorkoutController controller;
  final String primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final VoidCallback? onCancel;
  final String cancelLabel;
  final IconData? cancelIcon;

  @override
  Widget build(BuildContext context) {
    final saving = controller.saving.value;
    final cancel = TdButton(
      label: cancelLabel,
      icon: cancelIcon,
      kind: ButtonKind.secondary,
      height: 44,
      radius: TdSize.rXl,
      dimmed: saving,
      onPressed: saving ? null : onCancel,
    );
    final primary = TdButton(
      label: primaryLabel,
      icon: primaryIcon,
      height: 44,
      radius: TdSize.rXl,
      onPressed: saving ? null : onPrimary,
    );
    return Row(
      spacing: TdSize.sp10,
      children: [
        Expanded(child: cancel),
        Expanded(
          child: Opacity(opacity: saving ? 0.8 : 1, child: primary),
        ),
      ],
    );
  }
}

/// OpenPencil 00–01, 06–07: trim facts, trim bar, scrub hint and Save.
class EditWorkoutTrimSheet extends StatelessWidget {
  const EditWorkoutTrimSheet({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    final saving = state == EditWorkoutPageState.saving;
    final failed = state == EditWorkoutPageState.saveFailed;
    return EditWorkoutSheet(
      children: [
        EditWorkoutSheetHeader(
          caption: EditWorkoutCopy.trimCaption,
          icon: TdIcons.x,
          onTap: saving ? null : controller.close,
        ),
        const EditWorkoutSheetTitle(EditWorkoutCopy.trimTitle),
        if (failed) EditWorkoutFailureBanner(controller: controller),
        EditWorkoutTrimFacts(controller: controller),
        EditWorkoutTrimBar(controller: controller),
        EditWorkoutTimeAxis(
          start: controller.recordedStart.value,
          end: controller.recordedEnd.value,
        ),
        if (state == EditWorkoutPageState.trimDragging)
          EditWorkoutTrimHint(controller: controller)
        else
          Text(
            EditWorkoutCopy.dragHint,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              height: 15 / TdSize.fsSm,
              color: context.td.mut,
            ),
          ),
        _SheetButtons(
          controller: controller,
          primaryLabel: saving
              ? EditWorkoutCopy.saving
              : (failed ? EditWorkoutCopy.saveAgain : EditWorkoutCopy.save),
          primaryIcon: saving
              ? TdIcons.loader
              : (failed ? TdIcons.refreshCw : null),
          onPrimary: () =>
              unawaited(failed ? controller.retry() : controller.save()),
          onCancel: controller.close,
        ),
      ],
    );
  }
}

/// OpenPencil 02: the add workout sheet, with sport and day rows.
class EditWorkoutAddSheet extends StatelessWidget {
  const EditWorkoutAddSheet({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    final saving = state == EditWorkoutPageState.saving;
    final failed = state == EditWorkoutPageState.saveFailed;
    return EditWorkoutSheet(
      children: [
        EditWorkoutSheetHeader(
          caption: EditWorkoutCopy.addCaption,
          icon: TdIcons.x,
          onTap: saving ? null : controller.close,
        ),
        const EditWorkoutSheetTitle(EditWorkoutCopy.addTitle),
        if (failed) EditWorkoutFailureBanner(controller: controller),
        EditWorkoutTrimBar(controller: controller),
        EditWorkoutTimeAxis(
          start: controller.axisStart.value,
          end: controller.axisEnd.value,
          showMiddle: true,
        ),
        EditWorkoutSpanReadout(controller: controller),
        EditWorkoutAddRows(controller: controller),
        _SheetButtons(
          controller: controller,
          primaryLabel: saving
              ? EditWorkoutCopy.saving
              : (failed ? EditWorkoutCopy.saveAgain : EditWorkoutCopy.save),
          primaryIcon: saving
              ? TdIcons.loader
              : (failed ? TdIcons.refreshCw : null),
          onPrimary: () =>
              unawaited(failed ? controller.retry() : controller.save()),
          onCancel: controller.close,
        ),
      ],
    );
  }
}

/// OpenPencil 03: the suggested workout sheet.
class EditWorkoutSuggestedSheet extends StatelessWidget {
  const EditWorkoutSuggestedSheet({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    final saving = state == EditWorkoutPageState.saving;
    final failed = state == EditWorkoutPageState.saveFailed;
    final retryDismiss = controller.retryingDismiss;
    final served = controller.suggestion.value;
    return EditWorkoutSheet(
      children: [
        const EditWorkoutSheetHeader(
          caption: EditWorkoutCopy.suggestedCaption,
          icon: TdIcons.sparkles,
        ),
        const EditWorkoutSheetTitle(EditWorkoutCopy.suggestedTitle),
        if (failed) EditWorkoutFailureBanner(controller: controller),
        EditWorkoutTrimBar(controller: controller),
        EditWorkoutTimeAxis(
          start: served?.start ?? controller.start.value,
          end: served?.end ?? controller.end.value,
        ),
        EditWorkoutSuggestionFacts(controller: controller),
        _SheetButtons(
          controller: controller,
          primaryLabel: saving
              ? EditWorkoutCopy.saving
              : (retryDismiss
                    ? EditWorkoutCopy.retry
                    : (failed
                          ? EditWorkoutCopy.saveAgain
                          : EditWorkoutCopy.saveIt)),
          primaryIcon: saving
              ? TdIcons.loader
              : (failed ? TdIcons.refreshCw : TdIcons.check),
          onPrimary: () => unawaited(
            failed ? controller.retry() : controller.keepSuggestion(),
          ),
          cancelLabel: EditWorkoutCopy.notAWorkout,
          cancelIcon: TdIcons.x,
          onCancel: () => unawaited(_dismissAndClose(controller)),
        ),
      ],
    );
  }
}

/// OpenPencil 05: the dark toast with the label and, for trim and delete, Undo.
class EditWorkoutSavedToast extends StatelessWidget {
  const EditWorkoutSavedToast({
    super.key,
    required this.controller,
    required this.onUndo,
  });

  final EditWorkoutController controller;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final undoing = controller.undoing.value;
    final failed = controller.undoFailed.value;
    Widget pill(String label, VoidCallback onTap) => TdPill(
      label: label,
      fillColor: colors.bg,
      labelColor: colors.ink,
      onTap: onTap,
    );
    return TdToast(
      icon: failed ? TdIcons.triangleAlert : TdIcons.check,
      label: undoing
          ? EditWorkoutCopy.undoing
          : (failed
                ? EditWorkoutCopy.couldNotUndo
                : controller.savedMessage.value ?? ''),
      action: failed && !undoing
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp8,
              children: [
                pill(EditWorkoutCopy.retry, onUndo),
                pill(EditWorkoutCopy.close, controller.close),
              ],
            )
          : (controller.canUndo ? pill(EditWorkoutCopy.undo, onUndo) : null),
    );
  }
}

/// OpenPencil 04: the delete confirm dialog over the page.
class EditWorkoutDeleteDialog extends StatelessWidget {
  const EditWorkoutDeleteDialog({super.key, required this.controller});

  final EditWorkoutController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final saving = controller.saving.value;
    final failed = controller.saveFailed.value;
    return Container(
      width: 296,
      padding: const EdgeInsets.all(TdSize.sp20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Icon(TdIcons.trash2, size: 22, color: colors.onac),
            ),
            Text(
              controller.isLocalDiscard
                  ? EditWorkoutCopy.discardTitle
                  : EditWorkoutCopy.deleteTitle,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsH3,
                fontWeight: TdWeight.fwBold,
                letterSpacing: -0.5,
                height: 28 / TdSize.fsH3,
                color: colors.ink,
              ),
            ),
            Text(
              controller.isLocalDiscard
                  ? EditWorkoutCopy.discardBody
                  : EditWorkoutCopy.deleteBody,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                height: 17 / TdSize.fsLabel,
                color: colors.mut,
              ),
            ),
            if (failed)
              Text(
                controller.failureLine,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  height: 17 / TdSize.fsLabel,
                  color: colors.acx,
                ),
              ),
            _InkActionButton(
              icon: TdIcons.trash2,
              label: controller.isLocalDiscard
                  ? EditWorkoutCopy.discard
                  : EditWorkoutCopy.delete,
              disabled: saving,
              onTap: () => unawaited(controller.deleteWorkout()),
            ),
            TdButton(
              label: EditWorkoutCopy.keepIt,
              kind: ButtonKind.secondary,
              height: 46,
              radius: TdSize.rXl,
              dimmed: saving,
              onPressed: saving ? null : controller.close,
            ),
          ],
        ),
      ),
    );
  }
}

class _InkActionButton extends StatelessWidget {
  const _InkActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.disabled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final button = TdTap(
      onTap: disabled ? null : onTap,
      child: Container(
        width: double.infinity,
        height: 46,
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            Icon(icon, size: 17, color: colors.bg),
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                height: 20 / TdSize.fsTitleSm,
                color: colors.bg,
              ),
            ),
          ],
        ),
      ),
    );
    return disabled ? Opacity(opacity: 0.8, child: button) : button;
  }
}

Future<void> _dismissAndClose(EditWorkoutController controller) async {
  if (await controller.dismissSuggestion()) controller.close();
}
