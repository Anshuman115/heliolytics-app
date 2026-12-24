// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_discard_scope.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_legend.dart';
import 'package:heliolytics/core/widgets/components/td_load_failed.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toast.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/modules/band_alert_patterns/views/band_alert_patterns_copy.dart';

/// Strap › Y5 WhatsApp pattern and Y6 Call pattern: the typed ON/OFF pairs,
/// the buzz timeline they make and the test, reset and save actions.
class BandAlertPatternsView extends GetView<BandAlertPatternsController> {
  const BandAlertPatternsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final status = controller.status.value;
      final state = controller.pageState;
      final ready = status == LoadStatus.ready;
      final off =
          ready &&
          (state == PatternPageState.invalid ||
              state == PatternPageState.testError);
      return TdDiscardScope(
        dirty: controller.dirty,
        child: DayTone(
          state: off ? TdDayState.off : TdDayState.on,
          child: TdScreen(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                Builder(
                  builder: (context) => TdBackBar(
                    title:
                        controller.packageLabel ??
                        BandAlertPatternsCopy.title(controller.slot),
                    onBack: () => TdDiscardScope.leave(context),
                  ),
                ),
                if (status == LoadStatus.loading)
                  const TdSkeleton(
                    width: double.infinity,
                    height: 160,
                    radius: TdSize.rLg,
                  )
                else if (status == LoadStatus.failed)
                  TdLoadFailed(
                    caption: BandAlertPatternsCopy.failedCaption,
                    title: BandAlertPatternsCopy.failedTitle,
                    message: BandAlertPatternsCopy.failedMessage,
                    tryAgainLabel: BandAlertPatternsCopy.retry,
                    onTryAgain: () => unawaited(controller.load()),
                  )
                else ...[
                  _Hero(controller: controller, state: state),
                  _TimelineCard(controller: controller, state: state),
                  _PairsCard(controller: controller, state: state),
                  if (off) _Strip(controller: controller, state: state),
                  const Spacer(),
                  _Actions(controller: controller, state: state),
                  if (state == PatternPageState.saved) const _SavedToast(),
                  if (controller.saveFailed.value)
                    const TdToast(
                      icon: TdIcons.triangleAlert,
                      label: BandAlertPatternsCopy.toastSaveFailed,
                      size: TdToastSize.card,
                    ),
                  _Note(controller: controller, state: state),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// The big word, its chip and the line under them.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final totalMs = controller.totalMs;
    final word = BandAlertPatternsCopy.heroWord(state, totalMs / 1000);
    final wordColor = switch (state) {
      PatternPageState.invalid || PatternPageState.testError => colors.acx,
      _ => colors.ink,
    };
    final chip = switch (state) {
      PatternPageState.invalid => const TdPill(
        label: BandAlertPatternsCopy.chipInvalid,
        icon: TdIcons.triangleAlert,
        size: PillSize.compact,
      ),
      PatternPageState.testing => const TdPill(
        label: BandAlertPatternsCopy.chipTesting,
        icon: TdIcons.loader,
        size: PillSize.compact,
      ),
      PatternPageState.testError => const TdPill(
        label: BandAlertPatternsCopy.chipError,
        icon: TdIcons.triangleAlert,
        size: PillSize.compact,
      ),
      PatternPageState.saved => const TdPill(
        label: BandAlertPatternsCopy.chipSaved,
        icon: TdIcons.check,
        size: PillSize.compact,
      ),
      PatternPageState.edited => const TdPill(
        label: BandAlertPatternsCopy.chipEdited,
        icon: TdIcons.pencil,
        size: PillSize.compact,
      ),
      PatternPageState.defaultState =>
        controller.slot == PatternSlot.call
            ? const TdPill(
                label: BandAlertPatternsCopy.chipCallBuzz,
                icon: TdIcons.phone,
                size: PillSize.compact,
              )
            : const TdPill(
                label: BandAlertPatternsCopy.chipAppBuzz,
                icon: TdIcons.bell,
                size: PillSize.compact,
              ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp10,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp3,
                children: [
                  Text(
                    word,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsDisplaySm,
                      fontWeight: TdWeight.fwBold,
                      letterSpacing: -2,
                      color: wordColor,
                      height: 1,
                    ),
                  ),
                  if (state != PatternPageState.invalid &&
                      state != PatternPageState.testError)
                    Text(
                      BandAlertPatternsCopy.heroS,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValue,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 26 / TdSize.fsValue,
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: TdSize.sp4),
                child: chip,
              ),
            ],
          ),
          Text(
            (state == PatternPageState.testError
                    ? controller.testError.value
                    : null) ??
                BandAlertPatternsCopy.heroSub(
                  state,
                  controller.slot,
                  controller.pairCount,
                  totalMs,
                ),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 18 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// The buzz timeline card: the head, the bars, the ruler and the legend.
class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final totalMs = controller.totalMs;
    final head = switch (state) {
      PatternPageState.invalid => BandAlertPatternsCopy.timelineCantSave,
      PatternPageState.testing => BandAlertPatternsCopy.timelinePlaying,
      _ => BandAlertPatternsCopy.timelineSummary(totalMs, controller.pairCount),
    };
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp13,
        horizontal: TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Row(
            children: [
              Text(
                BandAlertPatternsCopy.timelineCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  color: colors.mut,
                ),
              ),
              const Spacer(),
              Text(
                head,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          _TimelineBars(controller: controller),
          Row(
            children: [
              Text(
                '0',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
              const Spacer(),
              Text(
                BandAlertPatternsCopy.rulerMiddle(totalMs),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
              const Spacer(),
              Text(
                BandAlertPatternsCopy.rulerTotal(totalMs),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              TdLegend(
                marker: _legendSquare(colors, on: true),
                label: BandAlertPatternsCopy.legendOn,
                fontSize: TdSize.fsXs,
                lineHeight: 13,
              ),
              TdLegend(
                marker: _legendSquare(colors, on: false),
                label: BandAlertPatternsCopy.legendOff,
                fontSize: TdSize.fsXs,
                lineHeight: 13,
              ),
              const Spacer(),
              Text(
                BandAlertPatternsCopy.legendWidth,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The bars: an On block over its label and an Off block at the foot, each
/// as wide as its milliseconds are of the total.
class _TimelineBars extends StatelessWidget {
  const _TimelineBars({required this.controller});

  final BandAlertPatternsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final steps = controller.steps;
    final totalMs = controller.totalMs;
    final gaps = steps.length > 1 ? (steps.length - 1) * TdSize.sp3 : 0.0;
    final width = MediaQuery.sizeOf(context).width - 64 - gaps;
    final widths = _widths(steps, totalMs, width);
    return SizedBox(
      height: 58,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp3,
        children: [
          for (var i = 0; i < steps.length; i++)
            _bar(colors, widths[i], steps[i], on: i.isEven),
        ],
      ),
    );
  }

  // Each bar takes its share of the width, at least 5 px; the widest bar
  // gives back what the minimums take, so the bars always fill the card.
  static List<double> _widths(List<int> steps, int totalMs, double width) {
    if (steps.isEmpty || totalMs <= 0 || width <= 0) {
      return [for (final _ in steps) 0.0];
    }
    final widths = [
      for (final ms in steps) (width * ms / totalMs).clamp(5.0, width),
    ];
    var excess = widths.fold<double>(0, (sum, w) => sum + w) - width;
    while (excess > 0) {
      var widest = 0;
      for (var i = 1; i < widths.length; i++) {
        if (widths[i] > widths[widest]) widest = i;
      }
      final give = widths[widest] - 5 > excess ? excess : widths[widest] - 5;
      if (give <= 0) break;
      widths[widest] -= give;
      excess -= give;
    }
    return widths;
  }

  Widget _bar(TdColors colors, double barWidth, int ms, {required bool on}) {
    final label = on && barWidth >= 40 ? '$ms' : null;
    return Container(
      width: barWidth,
      height: on ? 58 : 20,
      alignment: Alignment.center,
      padding: EdgeInsets.only(bottom: on ? TdSize.sp7 : TdSize.sp2),
      decoration: BoxDecoration(
        color: on ? colors.ac : colors.well,
        border: on ? null : Border.all(color: colors.df),
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
      child: label == null
          ? null
          : Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwBold,
                color: colors.onac,
                height: 1,
              ),
            ),
    );
  }
}

/// The editable pairs card: the head, one row per pair and Add pair.
class _PairsCard extends StatelessWidget {
  const _PairsCard({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dimmed = state == PatternPageState.testing;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp13,
        horizontal: TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Row(
            children: [
              Text(
                BandAlertPatternsCopy.pairsCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  color: colors.mut,
                ),
              ),
              const Spacer(),
              Text(
                BandAlertPatternsCopy.pairsRange,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
            ],
          ),
          for (var i = 0; i < controller.pairCount; i++)
            _PairRow(controller: controller, index: i),
          TdTap(
            onTap: dimmed ? null : controller.addPair,
            child: Container(
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: colors.df),
                borderRadius: BorderRadius.circular(TdSize.rMd),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp6,
                children: [
                  Icon(
                    TdIcons.plus,
                    size: 13,
                    color: dimmed ? colors.dim : colors.mut,
                  ),
                  Text(
                    BandAlertPatternsCopy.addPair,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwSemibold,
                      color: dimmed ? colors.dim : colors.mut,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One pair row: the index, the ON and OFF fields and the remove cross.
class _PairRow extends StatelessWidget {
  const _PairRow({required this.controller, required this.index});

  final BandAlertPatternsController controller;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp8,
      children: [
        Container(
          width: 22,
          height: 40,
          alignment: Alignment.center,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
            ),
          ),
        ),
        Expanded(
          child: _StepField(
            controller: controller,
            stepIndex: index * 2,
            label: BandAlertPatternsCopy.on,
          ),
        ),
        Expanded(
          child: _StepField(
            controller: controller,
            stepIndex: index * 2 + 1,
            label: BandAlertPatternsCopy.off,
          ),
        ),
        TdTap(
          label: BandAlertPatternsCopy.removeStep,
          onTap: () => controller.removePair(index),
          child: Container(
            width: 24,
            height: 40,
            alignment: Alignment.center,
            child: Icon(TdIcons.x, size: 15, color: colors.dim),
          ),
        ),
      ],
    );
  }
}

/// One ON or OFF field: its label over the typed value box.
class _StepField extends StatefulWidget {
  const _StepField({
    required this.controller,
    required this.stepIndex,
    required this.label,
  });

  final BandAlertPatternsController controller;
  final int stepIndex;
  final String label;

  @override
  State<_StepField> createState() => _StepFieldState();
}

class _StepFieldState extends State<_StepField> {
  late final TextEditingController _text = TextEditingController(
    text: _typed(),
  );
  late final Worker _worker;

  String _typed() {
    final steps = widget.controller.draft.value.steps;
    return widget.stepIndex < steps.length ? steps[widget.stepIndex] : '';
  }

  @override
  void initState() {
    super.initState();
    _worker = ever(widget.controller.draft, (_) => _sync());
  }

  void _sync() {
    final value = _typed();
    if (_text.text == value) return;
    _text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  void dispose() {
    _worker.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final outOfRange = widget.controller.draft.value.outOfRangeIndexes.contains(
      widget.stepIndex,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp3,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTiny,
            fontWeight: TdWeight.fwBold,
            letterSpacing: 1.2,
            color: colors.mut,
            height: 11 / TdSize.fsTiny,
          ),
        ),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rLg),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  cursorColor: colors.ac,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitle,
                    fontWeight: TdWeight.fwBold,
                    color: outOfRange ? colors.acx : colors.ink,
                    height: 22 / TdSize.fsTitle,
                  ),
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                  ),
                  onChanged: (value) =>
                      widget.controller.setStep(widget.stepIndex, value),
                ),
              ),
              Text(
                BandAlertPatternsCopy.ms,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The strip under the pairs card: the range line when invalid, or the no
/// reply line after a test got no answer.
class _Strip extends StatelessWidget {
  const _Strip({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final invalid = state == PatternPageState.invalid;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Row(
        spacing: TdSize.sp7,
        children: [
          Icon(TdIcons.triangleAlert, size: 14, color: colors.acx),
          Expanded(
            child: Text(
              invalid
                  ? BandAlertPatternsCopy.stripRangeOnly
                  : controller.testError.value ??
                        BandAlertPatternsCopy.stripNoReply,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwSemibold,
                color: colors.acx,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three actions: Test now or Buzzing, Reset and Save.
class _Actions extends StatelessWidget {
  const _Actions({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final testing = state == PatternPageState.testing;
    final invalid = state == PatternPageState.invalid;
    final saving = controller.saving.value;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: testing
              ? const TdButton(
                  label: BandAlertPatternsCopy.buzzing,
                  icon: TdIcons.loader,
                  kind: ButtonKind.secondary,
                  disabled: true,
                  height: 46,
                  radius: TdSize.rXl,
                )
              : TdButton(
                  label: BandAlertPatternsCopy.testNow,
                  icon: TdIcons.play,
                  kind: ButtonKind.secondary,
                  height: 46,
                  radius: TdSize.rXl,
                  onPressed: controller.test,
                ),
        ),
        Expanded(
          child: TdButton(
            label: BandAlertPatternsCopy.reset,
            icon: TdIcons.rotateCcw,
            kind: ButtonKind.secondary,
            disabled: testing,
            height: 46,
            radius: TdSize.rXl,
            onPressed: controller.reset,
          ),
        ),
        Expanded(
          child: TdButton(
            label: BandAlertPatternsCopy.save,
            icon: TdIcons.save,
            kind: ButtonKind.primary,
            disabled: invalid || testing || saving,
            height: 46,
            radius: TdSize.rXl,
            onPressed: controller.save,
          ),
        ),
      ],
    );
  }
}

/// The toast OpenPencil draws over the saved state. OpenPencil fills this pill `$navon`
/// in both modes, but the shared TdToast fills its ink, so dark mode
/// differs; that difference is reported, not worked around with a one off.
/// The shared card toast is centred, as OpenPencil draws it.
class _SavedToast extends StatelessWidget {
  const _SavedToast();

  @override
  Widget build(BuildContext context) {
    // OpenPencil holds the toast in a 52 px gap under the actions and centres a
    // 288 px pill in it. The shared card toast is centred, as OpenPencil draws it.
    return const Padding(
      padding: EdgeInsets.only(top: TdSize.sp10),
      child: SizedBox(
        height: 46,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 288,
              child: TdToast(
                icon: TdIcons.check,
                label: BandAlertPatternsCopy.toastSaved,
                size: TdToastSize.card,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hand note at the foot of the page, when OpenPencil draws one.
class _Note extends StatelessWidget {
  const _Note({required this.controller, required this.state});

  final BandAlertPatternsController controller;
  final PatternPageState state;

  @override
  Widget build(BuildContext context) {
    final note = BandAlertPatternsCopy.note(
      state,
      controller.slot,
      controller.pairCount,
      controller.totalMs,
    );
    if (note == null) return const SizedBox.shrink();
    return TdHandNote(note);
  }
}

/// One legend square: the filled On square or the empty Off square.
Widget _legendSquare(TdColors colors, {required bool on}) => Container(
  width: TdSize.sp10,
  height: TdSize.sp10,
  decoration: BoxDecoration(
    color: on ? colors.ac : colors.well,
    border: on ? null : Border.all(color: colors.df),
    borderRadius: BorderRadius.circular(TdSize.rBar),
  ),
);
