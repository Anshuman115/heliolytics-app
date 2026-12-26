// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_plan_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_copy.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_sheets.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Sleep › Sleep plan: the lights out time, the wake times, the need, the
/// learning progress and the last seven nights.
class SleepPlanView extends GetView<SleepPlanController> {
  const SleepPlanView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final warning =
          state == SleepPlanPageState.offline ||
          state == SleepPlanPageState.failed ||
          controller.saveFailed.value;
      final wake = state == SleepPlanPageState.editWake;
      final sheet = wake || state == SleepPlanPageState.editNeed;
      final saving = controller.saving.value;
      // Back and the scrim close the open sheet, and wait while it saves.
      final closeSheet = saving
          ? null
          : wake
          ? controller.closeEditWake
          : controller.closeEditNeed;
      // The toast sits outside TdScreen's Scaffold: the Material gives its
      // text the theme's style instead of the debug underline.
      final page = Material(
        type: MaterialType.transparency,
        child: DayTone(
          state: warning ? TdDayState.off : TdDayState.on,
          child: Stack(
            children: [
              TdScreen(child: _page(context, state)),
              TdModalLayer(
                label: wake ? SleepPlanCopy.wakeTime : SleepPlanCopy.sleepNeed,
                onDismiss: closeSheet,
                child: wake
                    ? SleepPlanWakeSheet(controller: controller)
                    : sheet
                    ? SleepPlanNeedSheet(controller: controller)
                    : null,
              ),
              // A sheet shows its own busy Save; a day chip and Retry have none.
              if (saving && !sheet)
                const Positioned(
                  left: TdSize.sp16,
                  right: TdSize.sp16,
                  bottom: TdSize.sp16,
                  child: TdToast(
                    icon: TdIcons.loader,
                    label: SleepPlanCopy.saving,
                  ),
                ),
            ],
          ),
        ),
      );
      return TdSheetScope(open: sheet, onClose: closeSheet, child: page);
    });
  }

  Widget _page(BuildContext context, SleepPlanPageState state) {
    final body = switch (state) {
      SleepPlanPageState.loading => const _Loading(),
      SleepPlanPageState.failed => _Failed(controller: controller),
      SleepPlanPageState.offline => _OfflinePage(controller: controller),
      SleepPlanPageState.notSet => _NotSetPage(controller: controller),
      SleepPlanPageState.learning => _LearningPage(controller: controller),
      SleepPlanPageState.set ||
      SleepPlanPageState.saved ||
      SleepPlanPageState.editWake ||
      SleepPlanPageState.editNeed => _SetPage(controller: controller),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdBackBar(title: SleepPlanCopy.title, padding: EdgeInsets.zero),
        Expanded(child: body),
        if (state == SleepPlanPageState.notSet)
          _PrimaryButton(
            label: SleepPlanCopy.setAPlan,
            icon: TdIcons.plus,
            onTap: controller.openEditWake,
          ),
        if (state == SleepPlanPageState.learning)
          _PrimaryButton(
            label: SleepPlanCopy.editPlan,
            icon: TdIcons.pencil,
            fill: context.td.well,
            color: context.td.ink,
            onTap: controller.openEditWake,
          ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.word,
    required this.sub,
    this.pill,
    this.pillTone = PillTone.accent,
    this.line = 86,
  });

  final String word;
  final String sub;
  final String? pill;
  final PillTone pillTone;

  /// The hero line's height, which is also its font size.
  final double line;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(left: TdSize.sp5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: line,
              child: TdBigNumber(
                value: word,
                fit: true,
                style: _sans(
                  size: line,
                  weight: TdWeight.fwBold,
                  height: 1,
                  letterSpacing: -3.5,
                ),
              ),
            ),
            const SizedBox(height: TdSize.sp6),
            SizedBox(
              height: 27,
              child: Row(
                children: [
                  Text(sub, style: _sans(color: td.mut)),
                  if (pill != null) ...[
                    const SizedBox(width: TdSize.sp10),
                    TdPill(label: pill!, tone: pillTone),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetPage extends StatelessWidget {
  const _SetPage({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) {
    final wake = controller.tonightWake ?? SleepPlanCopy.missing;
    final failed = controller.saveFailed.value;
    return Stack(
      children: [
        _PageBody(
          children: [
            if (failed) _SaveFailedBanner(controller: controller),
            _Hero(
              word: _heroWord(controller),
              sub: SleepPlanCopy.tonightWake(wake),
              pill: failed
                  ? SleepPlanCopy.notSavedPill
                  : SleepPlanCopy.lightsOut,
              pillTone: failed ? PillTone.well : PillTone.accent,
            ),
            _PlanCard(controller: controller),
            _WakeTimesCard(controller: controller),
            _WeekCard(controller: controller),
          ],
        ),
        if (controller.goalSavedMin.value != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: TdToast(
              icon: TdIcons.check,
              label: SleepPlanCopy.goalSaved(controller.goalSavedMin.value!),
            ),
          )
        else if (controller.saved.value)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: TdToast(
              icon: TdIcons.check,
              label: SleepPlanCopy.planSaved(wake),
            ),
          ),
      ],
    );
  }
}

/// The body every page draws: a 6 px top inset, then the blocks 10 px apart.
class _PageBody extends StatelessWidget {
  const _PageBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: children,
      ),
    );
  }
}

class _OfflinePage extends StatelessWidget {
  const _OfflinePage({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) {
    return _PageBody(
      children: [
        _Hero(
          word: _heroWord(controller),
          sub: SleepPlanCopy.tonightWake(
            controller.tonightWake ?? SleepPlanCopy.missing,
          ),
          pill: SleepPlanCopy.lightsOut,
        ),
        TdBanner(
          icon: TdIcons.wifiOff,
          title: SleepPlanCopy.offline,
          subtitle: SleepPlanCopy.savedPlanLine,
          actionLabel: SleepPlanCopy.retry,
          onAction: controller.load,
          size: TdBannerSize.problem,
          tone: TdBannerTone.accent,
        ),
        _PlanCard(controller: controller),
        _WakeTimesCard(controller: controller),
      ],
    );
  }
}

class _NotSetPage extends StatelessWidget {
  const _NotSetPage({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _page(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _page(BuildContext context) {
    final note = controller.note;
    final failed = controller.saveFailed.value;
    return _PageBody(
      children: [
        if (failed) _SaveFailedBanner(controller: controller),
        _Hero(
          word: SleepPlanCopy.noPlan,
          sub: SleepPlanCopy.pickWake,
          pill: failed ? SleepPlanCopy.notSavedPill : SleepPlanCopy.notSetChip,
          pillTone: PillTone.well,
          line: TdSize.fsNum72,
        ),
        _PreviewCard(controller: controller),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }
}

class _LearningPage extends StatelessWidget {
  const _LearningPage({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _page(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _page(BuildContext context) {
    final note = controller.note;
    final failed = controller.saveFailed.value;
    return _PageBody(
      children: [
        if (failed) _SaveFailedBanner(controller: controller),
        _Hero(
          word: (controller.wornNights ?? 0).toString(),
          sub: SleepPlanCopy.learningYourNeed,
          pill: failed
              ? SleepPlanCopy.notSavedPill
              : SleepPlanCopy.ofNights(controller.learningNights ?? 0),
          pillTone: PillTone.well,
          line: TdSize.fsHero,
        ),
        _LearningCard(controller: controller),
        _EstimateCard(controller: controller),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }
}

class _SaveFailedBanner extends StatelessWidget {
  const _SaveFailedBanner({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) {
    return TdBanner(
      icon: TdIcons.cloudOff,
      title: SleepPlanCopy.saveFailedTitle,
      subtitle: _saveFailureLine(controller),
      actionLabel: SleepPlanCopy.retry,
      onAction: controller.retrySave,
      size: TdBannerSize.offline,
    );
  }
}

String _saveFailureLine(SleepPlanController controller) {
  final error = controller.saveError.value;
  final message = error?.message;
  final status = error?.statusCode;
  final hasServerMessage =
      message != null &&
      message.isNotEmpty &&
      status != null &&
      status >= 400 &&
      status < 500;
  return hasServerMessage ? message : SleepPlanCopy.saveFailedSub;
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final target = controller.targetMin;
    final goal = controller.targetSource == SleepTargetSource.goal;
    return TdCard(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
      child: Column(
        children: [
          _PlanRow(
            icon: TdIcons.moon,
            label: SleepPlanCopy.need,
            value: target == null
                ? SleepPlanCopy.missing
                : SleepPlanCopy.hoursMinutes(target),
            pill: goal ? SleepPlanCopy.goal : null,
            // Edits wait on a saved copy, as the offline banner says.
            onTap: controller.offline ? null : controller.openEditNeed,
          ),
          _PlanRow(
            icon: TdIcons.alarmClock,
            label: SleepPlanCopy.wake,
            value: controller.tonightWake ?? SleepPlanCopy.missing,
            onTap: controller.offline ? null : controller.openEditWake,
          ),
          _PlanRow(
            icon: TdIcons.sunset,
            label: SleepPlanCopy.windDown,
            value: controller.windDownTime == null
                ? (controller.tonightOff
                      ? SleepPlanCopy.off
                      : SleepPlanCopy.missing)
                : SleepPlanCopy.windDownLine(
                    controller.windDownTime!,
                    on: controller.windDownOn,
                  ),
            onTap: () async {
              await Get.toNamed<void>(Routes.windDown);
              await controller.refreshPlan();
            },
          ),
          _PlanRow(
            icon: TdIcons.vibrate,
            label: SleepPlanCopy.wakeBuzz,
            value: switch (controller.wakeAlarmOn) {
              null => SleepPlanCopy.missing,
              true => SleepPlanCopy.on,
              false => SleepPlanCopy.off,
            },
            onTap: () => Get.toNamed<void>(Routes.sleepWakeBuzz),
            last: true,
          ),
        ],
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.icon,
    required this.label,
    required this.value,
    this.pill,
    this.onTap,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;

  /// A status chip before the value, such as the `goal` chip the plan draws
  /// once the sleep goal drives bedtime. The row grows to 51 px for it.
  final String? pill;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: TdTap(
        onTap: onTap,
        child: Container(
          height: pill == null ? 44 : 51,
          margin: const EdgeInsets.symmetric(horizontal: TdSize.sp20),
          decoration: BoxDecoration(
            border: last
                ? null
                : Border(bottom: BorderSide(color: td.line, width: 1)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: td.acx),
              const SizedBox(width: TdSize.sp12),
              Text(
                label,
                style: _sans(size: TdSize.fsBodyLg, weight: TdWeight.fwMedium),
              ),
              const Spacer(),
              if (pill != null) ...[
                TdPill(label: pill!, tone: PillTone.well),
                const SizedBox(width: TdSize.sp10),
              ],
              Text(
                value,
                style: _sans(size: TdSize.fsBodyLg, weight: TdWeight.fwBold),
              ),
              const SizedBox(width: TdSize.sp10),
              if (onTap == null)
                const SizedBox(width: 16)
              else
                Icon(TdIcons.chevronRight, size: 16, color: td.dim),
            ],
          ),
        ),
      ),
    );
  }
}

class _WakeTimesCard extends StatelessWidget {
  const _WakeTimesCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final days = controller.planDays;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const _Caption(SleepPlanCopy.wakeTimes),
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: _WakeTile(
                  label: SleepPlanCopy.weekdays,
                  value:
                      controller.plan.value?.wakeWeekday ??
                      SleepPlanCopy.missing,
                ),
              ),
              Expanded(
                child: _WakeTile(
                  label: SleepPlanCopy.weekend,
                  value:
                      controller.plan.value?.wakeWeekend ??
                      SleepPlanCopy.missing,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (
                var index = 0;
                index < SleepPlanCopy.dayLetters.length;
                index++
              )
                _DayChip(
                  letter: SleepPlanCopy.dayLetters[index],
                  on: index < days.length ? days[index] : false,
                  onTap: controller.canSave
                      ? () => controller.toggleNight(index)
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WakeTile extends StatelessWidget {
  const _WakeTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: Container(
        height: 68,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp14,
          vertical: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: _sans(
                size: TdSize.fsSm,
                color: td.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
            const SizedBox(height: TdSize.sp3),
            Text(
              value,
              style: _sans(
                size: TdSize.fsHand,
                weight: TdWeight.fwBold,
                height: 27 / TdSize.fsHand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hero word: lights out, `Off` for a night the plan skips, else a dash.
String _heroWord(SleepPlanController controller) =>
    controller.bedtime ??
    (controller.tonightOff ? SleepPlanCopy.off : SleepPlanCopy.missing);

class _DayChip extends StatelessWidget {
  const _DayChip({required this.letter, required this.on, required this.onTap});

  final String letter;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final chip = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? td.ac : td.well,
        shape: BoxShape.circle,
      ),
      child: Text(
        letter,
        style: _sans(weight: TdWeight.fwBold, color: on ? td.onac : td.mut),
      ),
    );
    return Semantics(
      button: onTap != null,
      toggled: on,
      child: TdTap(
        onTap: onTap,
        child: Opacity(opacity: onTap == null ? 0.55 : 1, child: chip),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) {
    final nights = controller.weekNights;
    final total = nights.length;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _Caption(SleepPlanCopy.lastSevenNights),
                Text(
                  SleepPlanCopy.nightsOnPlan(controller.weekOnPlan, total),
                  style: _sans(size: TdSize.fsLabel, weight: TdWeight.fwBold),
                ),
              ],
            ),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = 0; index < total; index++)
                _NightDot(
                  result: nights[index]?.result,
                  today: index == total - 1,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One of the last seven nights: a hit, a near miss, a miss or tonight.
class _NightDot extends StatelessWidget {
  const _NightDot({this.result, required this.today});

  final String? result;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    if (today) {
      return Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(shape: BoxShape.circle, color: td.ac),
      );
    }
    return switch (result) {
      'hit' => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(shape: BoxShape.circle, color: td.dg),
      ),
      'near' => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: td.df, width: 2),
        ),
      ),
      'miss' => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(shape: BoxShape.circle, color: td.dl),
      ),
      _ => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: td.dl, width: 1.5),
        ),
      ),
    };
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final td = context.td;
    final need = controller.needMin;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _Caption(SleepPlanCopy.fromYourAge),
                Text(
                  SleepPlanCopy.age(controller.ageYears),
                  style: _sans(size: TdSize.fsLabel, color: td.mut),
                ),
              ],
            ),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.need,
                  value: need == null
                      ? SleepPlanCopy.missing
                      : SleepPlanCopy.hoursMinutes(need),
                  filled: true,
                ),
              ),
              const Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.wake,
                  value: SleepPlanCopy.missing,
                ),
              ),
              const Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.lightsOut,
                  value: SleepPlanCopy.missing,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                SleepPlanCopy.thisWeek,
                style: _sans(size: TdSize.fsLabel, color: td.mut),
              ),
              Row(
                spacing: TdSize.sp8,
                children: [
                  for (var index = 0; index < 7; index++) const _EmptyWeekDot(),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyWeekDot extends StatelessWidget {
  const _EmptyWeekDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: context.td.dl, width: 1.5),
      ),
    );
  }
}

class _SignalTile extends StatelessWidget {
  const _SignalTile({
    required this.label,
    required this.value,
    this.filled = false,
  });

  final String label;
  final String value;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: Container(
        height: 57,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: filled ? td.well : null,
          border: filled ? null : Border.all(color: td.df),
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: _sans(size: TdSize.fsCaption, color: td.mut),
            ),
            const SizedBox(height: TdSize.sp2),
            Text(
              value,
              style: _sans(
                size: TdSize.fsValue,
                weight: TdWeight.fwBold,
                color: filled ? td.ink : td.dim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LearningCard extends StatelessWidget {
  const _LearningCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final td = context.td;
    final grid = controller.learningGrid;
    final today = controller.learningTodayCell;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        21,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _Caption(SleepPlanCopy.nightsWorn),
                Text(
                  SleepPlanCopy.nightsWornValue(
                    controller.wornNights ?? 0,
                    controller.learningNights ?? 0,
                  ),
                  style: _sans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwBold,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              for (var row = 0; row < 3; row++)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (var column = 0; column < 10; column++)
                      TdDot(kind: _gridKind(grid, row * 10 + column, today)),
                  ],
                ),
            ],
          ),
          Text(
            SleepPlanCopy.planUses(
              SleepPlanCopy.hoursMinutes(controller.needMin ?? 450),
            ),
            style: _sans(
              size: TdSize.fsLabel,
              color: td.mut,
              height: 14 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

DotKind _gridKind(List<ReadinessBand?> grid, int index, int today) {
  if (index == today) return DotKind.today;
  if (index >= grid.length) return DotKind.empty;
  return switch (grid[index]) {
    ReadinessBand.good => DotKind.good,
    ReadinessBand.fair => DotKind.fair,
    ReadinessBand.low => DotKind.low,
    null => DotKind.empty,
  };
}

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws it.
  Widget _card(BuildContext context) {
    final need = controller.needMin;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Caption(SleepPlanCopy.estimatedPlan),
              TdPill(
                label: SleepPlanCopy.defaultChip,
                tone: PillTone.well,
                size: PillSize.compact,
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.need,
                  value: need == null
                      ? SleepPlanCopy.missing
                      : SleepPlanCopy.hoursMinutes(need),
                  filled: true,
                ),
              ),
              Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.wake,
                  value: controller.tonightWake ?? SleepPlanCopy.missing,
                  filled: true,
                ),
              ),
              Expanded(
                child: _SignalTile(
                  label: SleepPlanCopy.lightsOut,
                  value: _heroWord(controller),
                  filled: true,
                ),
              ),
            ],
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
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TdCard(width: 240, height: 84, color: td.well),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 150,
              height: 12,
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rSm),
              ),
            ),
          ),
          TdCard(
            padding: const EdgeInsets.symmetric(
              horizontal: TdSize.sp20,
              vertical: TdSize.sp18,
            ),
            child: Column(
              spacing: TdSize.sp16,
              children: [
                for (var row = 0; row < 4; row++)
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TdSkeleton(width: 110, height: 14, radius: TdSize.rPill),
                      TdSkeleton(width: 60, height: 14, radius: TdSize.rPill),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: TdSize.sp28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp8,
              children: [
                for (var row = 0; row < 3; row++)
                  Row(
                    spacing: TdSize.sp8,
                    children: [
                      for (var column = 0; column < 10; column++)
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: td.dl, width: 1.5),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.controller});

  final SleepPlanController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp10,
        children: [
          Text(
            SleepPlanCopy.couldNotLoad,
            style: _sans(size: TdSize.fsTitleSm, weight: TdWeight.fwBold),
          ),
          Text(SleepPlanCopy.planDidNotArrive, style: _sans(color: td.mut)),
          TdPill(
            label: SleepPlanCopy.retry,
            tone: PillTone.ink,
            size: PillSize.compact,
            onTap: controller.load,
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.fill,
    this.color,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final background = fill ?? td.ac;
    final foreground = color ?? td.onac;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            Icon(icon, size: 18, color: foreground),
            Text(
              label,
              style: _sans(
                size: TdSize.fsTitleSm,
                weight: TdWeight.fwBold,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: _sans(
        size: TdSize.fsCaption,
        weight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: 1.3,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}

TextStyle _sans({
  double size = TdSize.fsBody,
  FontWeight weight = TdWeight.fwRegular,
  Color? color,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);
