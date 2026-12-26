// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_trim_bar.dart';

/// Sleep › Sleep times: the two handles that trim a session's bed and wake
/// times, the heart rate line behind them and the save.
class AdjustSleepView extends GetView<AdjustSleepController> {
  const AdjustSleepView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        final ready =
            state != AdjustSleepPageState.loading &&
            state != AdjustSleepPageState.error;
        // Read here: the children below redraw with this Obx.
        final saving = controller.saving.value;
        final note = controller.note;
        final page = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            TdBackBar(
              title: controller.nap
                  ? SleepEditCopy.napTimes
                  : SleepEditCopy.sleepTimes,
              onBack: () => TdDiscardScope.leave(context),
            ),
            if (state == AdjustSleepPageState.loading) const _Loading(),
            if (state == AdjustSleepPageState.error) _Error(controller),
            if (ready) ...[
              _Hero(controller: controller, state: state),
              if (state == AdjustSleepPageState.invalidTimes)
                const TdBanner(
                  icon: TdIcons.clockAlert,
                  title: SleepEditCopy.wakeBeforeBed,
                  subtitle: SleepEditCopy.moveHandle,
                  size: TdBannerSize.problem,
                  tone: TdBannerTone.accent,
                  radius: TdSize.r22,
                ),
              if (state == AdjustSleepPageState.saveFailed)
                TdBanner(
                  icon: TdIcons.cloudOff,
                  title: SleepEditCopy.couldNotSave,
                  subtitle: _saveFailureLine(controller),
                  actionLabel: SleepEditCopy.retry,
                  onAction: controller.retry,
                  size: TdBannerSize.problem,
                  tone: TdBannerTone.accent,
                  radius: TdSize.r22,
                  actionColor: colors.acOnInk,
                ),
              _TrimCard(controller: controller, note: note),
              _Steppers(controller: controller, saving: saving),
              const Spacer(),
              _Actions(controller: controller, saving: saving),
              if (state == AdjustSleepPageState.saved)
                TdToast(
                  icon: TdIcons.check,
                  label: SleepEditCopy.savedToast(controller.savedScore.value),
                ),
            ],
          ],
        );
        return TdDiscardScope(dirty: controller.dirty, child: page);
      }),
    );
  }
}

String _saveFailureLine(AdjustSleepController controller) {
  final message = controller.saveError.value?.message;
  return message == null || message.isEmpty
      ? SleepEditCopy.noCloudEditsKept
      : message;
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final AdjustSleepController controller;
  final AdjustSleepPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final nap = controller.nap;
    final (label, tone) = switch (state) {
      AdjustSleepPageState.trimBar => (SleepEditCopy.strapTimes, PillTone.well),
      AdjustSleepPageState.trimming => (SleepEditCopy.edited, PillTone.accent),
      AdjustSleepPageState.saved when controller.edited => (
        SleepEditCopy.edited,
        PillTone.accent,
      ),
      AdjustSleepPageState.saved => (SleepEditCopy.strapTimes, PillTone.well),
      AdjustSleepPageState.saveFailed => (
        SleepEditCopy.notSaved,
        PillTone.well,
      ),
      _ => (SleepEditCopy.checkTimes, PillTone.well),
    };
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
          children: [
            Text(
              SleepEditCopy.duration(controller.durationMin),
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: nap ? TdSize.fsDisplay : TdSize.fsNum72,
                fontWeight: TdWeight.fwBold,
                letterSpacing: -3.5,
                height: 1,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: TdSize.sp6),
            SizedBox(
              height: 27,
              child: Row(
                spacing: TdSize.sp8,
                children: [
                  Text(
                    state == AdjustSleepPageState.invalidTimes
                        ? SleepEditCopy.upBeforeBed
                        : SleepEditCopy.inBedLine(
                            controller.startClockMin,
                            controller.endClockMin,
                          ),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      height: 18 / TdSize.fsBody,
                      color: colors.mut,
                    ),
                  ),
                  if (nap)
                    const TdPill(
                      label: SleepEditCopy.napPill,
                      tone: PillTone.well,
                    )
                  else
                    TdPill(label: label, tone: tone),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrimCard extends StatelessWidget {
  const _TrimCard({required this.controller, required this.note});

  final AdjustSleepController controller;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final caption = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      height: 14 / TdSize.fsCaption,
      color: colors.mut,
    );
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            children: [
              Text(SleepEditCopy.dragEnds, style: caption),
              const Spacer(),
              Text(
                SleepEditCopy.dayCaption(controller.dayKey ?? '2026-01-01'),
                style: caption,
              ),
            ],
          ),
          SleepTrimBar(controller: controller),
          _axisRow(
            caption.copyWith(letterSpacing: 0, fontWeight: TdWeight.fwRegular),
          ),
          Text(
            SleepEditCopy.heartRateCaption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwMedium,
              height: 15 / TdSize.fsSm,
              color: colors.mut,
            ),
          ),
          if (note != null) TdHandNote(note!),
        ],
      ),
    );
  }

  /// The round hours across the axis, the first left, the last right.
  Widget _axisRow(TextStyle caption) {
    final labels = _axisLabels();
    if (labels.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 14,
      child: Stack(
        children: [
          for (var index = 0; index < labels.length; index++)
            Align(
              alignment: Alignment(
                labels.length == 1 ? 0 : 2 * (index / (labels.length - 1)) - 1,
                0,
              ),
              child: Text(labels[index], style: caption),
            ),
        ],
      ),
    );
  }

  /// The round hours across the axis: three hour steps on a night, two on a
  /// short nap.
  List<String> _axisLabels() {
    final start = controller.axisStartMin;
    final end = controller.axisEndMin;
    if (start == null || end == null || end <= start) return const [];
    final span = end - start;
    final short = span <= 6 * 60;
    final step = short ? 2 * 60 : 3 * 60;
    final firstHour = short ? (start ~/ 60) * 60 : ((start + 59) ~/ 60) * 60;
    final labels = <String>[];
    for (var minute = firstHour; minute <= end; minute += step) {
      if (minute < start) continue;
      labels.add(SleepEditCopy.clock(minute));
    }
    return labels;
  }
}

class _Steppers extends StatelessWidget {
  const _Steppers({required this.controller, required this.saving});

  final AdjustSleepController controller;
  final bool saving;

  static const int stepMin = AdjustSleepController.stepMin;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final nap = controller.nap;
    final invalid = controller.pageState == AdjustSleepPageState.invalidTimes;
    final first = controller.strapStartMin;
    final last = controller.strapEndMin;
    // A handle stays inside the strap's times, so a step past one is no step.
    bool canGoEarlier(int minutes) =>
        !saving && first != null && minutes > first;
    bool canGoLater(int minutes) => !saving && last != null && minutes < last;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _Step(
            caption: nap ? SleepEditCopy.start : SleepEditCopy.bed,
            clock: controller.startClockMin,
            color: invalid ? colors.dim : colors.ink,
            onMinus: canGoEarlier(controller.startMin)
                ? () => controller.setStart(controller.startMin - stepMin)
                : null,
            onPlus: canGoLater(controller.startMin)
                ? () => controller.setStart(controller.startMin + stepMin)
                : null,
          ),
        ),
        Expanded(
          child: _Step(
            caption: nap ? SleepEditCopy.end : SleepEditCopy.up,
            clock: controller.endClockMin,
            color: colors.ink,
            onMinus: canGoEarlier(controller.endMin)
                ? () => controller.setEnd(controller.endMin - stepMin)
                : null,
            onPlus: canGoLater(controller.endMin)
                ? () => controller.setEnd(controller.endMin + stepMin)
                : null,
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.caption,
    required this.clock,
    required this.color,
    required this.onMinus,
    required this.onPlus,
  });

  final String caption;
  final int clock;
  final Color color;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp12,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The clock says the caption, as the buttons beside it stay apart.
          ExcludeSemantics(
            child: Text(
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
          ),
          const SizedBox(height: TdSize.sp4),
          SizedBox(
            height: 28,
            child: Row(
              children: [
                Text(
                  SleepEditCopy.clock(clock),
                  semanticsLabel: SleepEditCopy.clockSpoken(caption, clock),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH3,
                    fontWeight: TdWeight.fwBold,
                    height: 28 / TdSize.fsH3,
                    color: color,
                  ),
                ),
                const Spacer(),
                _RoundButton(
                  icon: TdIcons.minus,
                  label: SleepEditCopy.earlier(caption),
                  onPressed: onMinus,
                ),
                const SizedBox(width: TdSize.sp6),
                _RoundButton(
                  icon: TdIcons.plus,
                  label: SleepEditCopy.later(caption),
                  onPressed: onPlus,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onPressed,
      label: label,
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors.card, shape: BoxShape.circle),
        child: Icon(
          icon,
          size: 14,
          color: onPressed == null ? colors.dim : colors.ink,
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller, required this.saving});

  final AdjustSleepController controller;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdButton(
          label: SleepEditCopy.useStrapTimes,
          icon: TdIcons.rotateCcw,
          kind: ButtonKind.secondary,
          disabled: !controller.edited,
          onPressed: controller.useStrapTimes,
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: TdButton(
                label: SleepEditCopy.cancel,
                kind: ButtonKind.secondary,
                onPressed: () => TdDiscardScope.leave(context),
              ),
            ),
            Expanded(
              child: TdButton(
                label: saving ? SleepEditCopy.saving : SleepEditCopy.save,
                icon: saving ? TdIcons.loader : TdIcons.check,
                disabled: !saving && !controller.canSave,
                onPressed: saving ? null : () => controller.save(),
              ),
            ),
          ],
        ),
      ],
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
        TdSkeleton(height: 72, radius: TdSize.rXl),
        TdSkeleton(height: 273, radius: TdSize.rCard),
        TdSkeleton(height: 66, radius: TdSize.rButton),
      ],
    );
  }
}

class _Error extends StatelessWidget {
  const _Error(this.controller);

  final AdjustSleepController controller;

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
