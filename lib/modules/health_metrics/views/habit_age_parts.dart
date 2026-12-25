// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/withheld_card.dart';

const EdgeInsets _cardPadding = EdgeInsets.symmetric(
  vertical: TdSize.sp18,
  horizontal: TdSize.sp20,
);

/// The page's back bar: back, the title, and the info sheet.
class HabitAgeBackBar extends StatelessWidget {
  const HabitAgeBackBar({super.key, required this.onInfo});

  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 42),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            label: HealthMetricsCopy.back,
            onPressed: Get.back,
          ),
          Expanded(
            child: Text(
              HabitAgeCopy.title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -0.2,
              ),
            ),
          ),
          TdIconButton(
            icon: TdIcons.info,
            iconSize: 17,
            label: HabitAgeCopy.about,
            onPressed: onInfo,
          ),
        ],
      ),
    );
  }
}

/// The estimate: its Sunday, the age and range on the age scale, the change
/// since the Sunday before, the pace, the six habits and the next update.
class HabitAgeEstimate extends StatelessWidget {
  const HabitAgeEstimate({
    super.key,
    required this.controller,
    this.offline = false,
  });

  final HabitAgeController controller;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final week = controller.habitAge.value!;
    final age = week.age;
    final low = week.low;
    final high = week.high;
    final change = week.changeFromLastWeek;
    final note = offline ? HabitAgeCopy.savedCopyNote : controller.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: HabitAgeCopy.day(week.asOf),
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                runSpacing: TdSize.sp8,
                children: [
                  if (age != null)
                    _HeroNumber(value: '$age', color: td.ink),
                  if (low != null && high != null)
                    TdPill(
                      label: HabitAgeCopy.likelyRange(low, high),
                      size: PillSize.action,
                    ),
                ],
              ),
              if (week.early)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: TdPill(
                    label: HabitAgeCopy.earlyChip,
                    size: PillSize.action,
                    tone: PillTone.well,
                  ),
                ),
              if (change != null)
                Text(
                  HabitAgeCopy.change(change),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwSemibold,
                    color: td.ink,
                  ),
                ),
              if (week.chronologicalAge case final realAge?)
                HabitAgeAgeScale(
                  age: age,
                  low: low,
                  high: high,
                  realAge: realAge,
                ),
              const _Quiet(HabitAgeCopy.estimateLine),
              if (note != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TdHandNote(note),
                ),
            ],
          ),
        ),
        if (week.pace case final pace?)
          HabitAgePaceCard(pace: pace, word: controller.paceWord!),
        if (week.habits.isNotEmpty) HabitAgeHabits(week: week),
        _NextUpdate(text: HabitAgeCopy.nextUpdate(week.nextUpdate)),
      ],
    );
  }
}

class _HeroNumber extends StatelessWidget {
  const _HeroNumber({required this.value, required this.color});

  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp6,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHero,
              fontWeight: TdWeight.fwBold,
              color: color,
              letterSpacing: -2,
              height: 91 / TdSize.fsHero,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp2),
            child: Text(
              HabitAgeCopy.unit,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwSemibold,
                color: context.td.mut,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The habits behind the estimate, the largest effect first.
class HabitAgeHabits extends StatelessWidget {
  const HabitAgeHabits({super.key, required this.week});

  final HabitAgeWeek week;

  @override
  Widget build(BuildContext context) {
    final workouts = week.coverage.vo2maxWorkouts;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CaptionRow(
            left: HabitAgeCopy.habitsCaption,
            right: HabitAgeCopy.habitsWindow(week.coverage.spanDays),
          ),
          for (final habit in week.habits)
            HabitAgeHabitRow(
              habit: habit,
              note: habit.reason == 'not_enough_workouts'
                  ? HabitAgeCopy.needsWorkouts(workouts.n, workouts.of)
                  : null,
            ),
          if (week.capped)
            const Padding(
              padding: EdgeInsets.only(top: TdSize.sp10),
              child: _Quiet(HabitAgeCopy.capped),
            ),
        ],
      ),
    );
  }
}

/// One habit: its name, what was observed, the typical value, the effect and
/// the younger/older bar on the shared scale.
class HabitAgeHabitRow extends StatelessWidget {
  const HabitAgeHabitRow({super.key, required this.habit, this.note});

  final HabitAgeHabit habit;

  /// Why nothing was observed.
  final String? note;

  static const double _maxYears = 1.5;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final effect = habit.effectYears;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp7,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              Icon(_icon(habit.key), size: 18, color: td.acx),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      habit.label,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwSemibold,
                        color: td.ink,
                      ),
                    ),
                    if (habit.input case final input?) _Quiet(input),
                    _Quiet(HabitAgeCopy.typical(habit.typical)),
                    if (note case final note?) _Quiet(note),
                  ],
                ),
              ),
              Text(
                HabitAgeCopy.habitEffect(effect),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  color: effect == null || effect == 0 ? td.mut : td.ink,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 8,
            child: CustomPaint(
              painter: _EffectTrackPainter(
                track: td.well,
                tick: td.dim,
                bar: td.dg,
                years: effect,
                maxYears: _maxYears,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _icon(String key) => switch (key) {
    'strength' => TdIcons.dumbbell,
    'vo2max' => TdIcons.gauge,
    'steps' => TdIcons.footprints,
    'regularity' => TdIcons.moon,
    'resting_hr' => TdIcons.heart,
    'sleep' => TdIcons.bed,
    _ => TdIcons.activity,
  };
}

/// The likely range and the user's age on a scale from eight years either side
/// of their age.
class HabitAgeAgeScale extends StatelessWidget {
  const HabitAgeAgeScale({
    super.key,
    required this.realAge,
    this.age,
    this.low,
    this.high,
  });

  final int? age;
  final int? low;
  final int? high;
  final int realAge;

  static const double _halfSpan = 8;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: TdSize.sp10),
          child: SizedBox(
            height: TdSize.sp10,
            child: CustomPaint(
              painter: _AgeScalePainter(
                track: td.well,
                range: td.ac,
                tick: td.ink,
                start: _fraction(low),
                end: _fraction(high),
                you: 0.5,
              ),
            ),
          ),
        ),
        Text(
          HabitAgeCopy.youAge(realAge),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwSemibold,
            color: td.mut,
          ),
        ),
      ],
    );
  }

  double? _fraction(int? value) {
    if (value == null) return null;
    return ((value - (realAge - _halfSpan)) / (_halfSpan * 2)).clamp(0.0, 1.0);
  }
}

/// Pace of aging: the marker on the fixed −1x to 3x scale.
class HabitAgePaceCard extends StatelessWidget {
  const HabitAgePaceCard({super.key, required this.pace, required this.word});

  final double pace;
  final HabitAgePace word;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (name, note) = switch (word) {
      HabitAgePace.slower => (
        HabitAgeCopy.paceSlower,
        HabitAgeCopy.paceNoteSlower,
      ),
      HabitAgePace.same => (HabitAgeCopy.paceSame, HabitAgeCopy.paceNoteSame),
      HabitAgePace.faster => (
        HabitAgeCopy.paceFaster,
        HabitAgeCopy.paceNoteFaster,
      ),
    };
    final fraction = ((pace + 1) / 4).clamp(0.0, 1.0);
    return TdCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          _CaptionRow(
            left: HabitAgeCopy.paceCaption,
            right: HabitAgeCopy.pace(name, pace),
          ),
          SizedBox(
            height: 30,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  top: TdSize.sp11,
                  bottom: TdSize.sp11,
                  child: CustomPaint(
                    painter: _PaceScalePainter(track: td.well, tick: td.dim),
                  ),
                ),
                Align(
                  alignment: Alignment(fraction * 2 - 1, 0),
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: td.ac, width: 1.5),
                    ),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: td.ac,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tick in HabitAgeCopy.paceTicks)
                Text(
                  tick,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: td.dim,
                  ),
                ),
            ],
          ),
          _Quiet(note),
        ],
      ),
    );
  }
}

/// Building: the real age for now, the days of data so far and when the first
/// estimate can come.
class HabitAgeBuilding extends StatelessWidget {
  const HabitAgeBuilding({super.key, required this.controller});

  final HabitAgeController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final week = controller.habitAge.value!;
    final withheld = week.withheld!;
    final have = withheld.have;
    final need = withheld.need;
    final note = controller.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              const _CaptionRow(left: HabitAgeCopy.caption),
              if (week.chronologicalAge case final realAge?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: _HeroNumber(value: '$realAge', color: td.dim),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TdPill(
                  label: HabitAgeCopy.chip(withheld.reason),
                  size: PillSize.action,
                  tone: PillTone.well,
                  labelColor: td.mut,
                ),
              ),
              if (note != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TdHandNote(note),
                ),
            ],
          ),
        ),
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.wearCaption,
                right: have == null || need == null
                    ? null
                    : HabitAgeCopy.wearCount(have, need),
              ),
              if (have != null && need != null)
                _WearDots(worn: have, of: need),
              _Quiet(HabitAgeCopy.withheld(withheld)),
            ],
          ),
        ),
        _NextUpdate(text: HabitAgeCopy.firstEstimate(week.nextUpdate)),
      ],
    );
  }
}

class _WearDots extends StatelessWidget {
  const _WearDots({required this.worn, required this.of});

  final int worn;
  final int of;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        for (var start = 0; start < of; start += 10)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = start; index < of && index < start + 10; index++)
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index >= worn
                        ? null
                        : index == worn - 1
                        ? td.ac
                        : td.dg,
                    border: index < worn
                        ? null
                        : Border.all(color: td.dl, width: 1.5),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Any other withheld estimate: the empty number, why, and the one button that
/// fixes it.
class HabitAgeWithheldEstimate extends StatelessWidget {
  const HabitAgeWithheldEstimate({
    super.key,
    required this.controller,
    required this.onAction,
  });

  final HabitAgeController controller;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final week = controller.habitAge.value!;
    final withheld = week.withheld!;
    final note = controller.note;
    final preparing = withheld.reason == HabitAgeWithheldReason.preparing;
    final icon = switch (withheld.reason) {
      HabitAgeWithheldReason.needsBirthDate ||
      HabitAgeWithheldReason.needsSex => TdIcons.user,
      _ => TdIcons.watch,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: HabitAgeCopy.day(week.asOf),
              ),
              const SizedBox(height: 56, child: _PendingNumber(width: 80)),
              Align(
                alignment: Alignment.centerLeft,
                child: TdPill(
                  label: HabitAgeCopy.chip(withheld.reason),
                  icon: icon,
                  size: PillSize.action,
                  tone: PillTone.well,
                  labelColor: context.td.mut,
                ),
              ),
              if (note != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TdHandNote(note),
                ),
            ],
          ),
        ),
        WithheldCard(
          caption: preparing
              ? HabitAgeCopy.preparingCaption
              : HabitAgeCopy.withheldCaption,
          message: HabitAgeCopy.withheld(withheld),
          actionLabel: HabitAgeCopy.action(withheld.reason),
          onAction: onAction,
        ),
        if (!preparing)
          _NextUpdate(text: HabitAgeCopy.nextUpdate(week.nextUpdate)),
      ],
    );
  }
}

/// Loading.
class HabitAgeLoading extends StatelessWidget {
  const HabitAgeLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              TdSkeleton(
                width: 120,
                height: 16,
                radius: TdSize.rPill,
                tone: SkeletonTone.dl,
              ),
              TdSkeleton(
                width: 128,
                height: 58,
                radius: TdSize.rPill,
                tone: SkeletonTone.dl,
              ),
              TdSkeleton(
                width: 288,
                height: 10,
                radius: TdSize.rPill,
                tone: SkeletonTone.dl,
              ),
              TdSkeleton(
                width: 200,
                height: 10,
                radius: TdSize.rPill,
                tone: SkeletonTone.dl,
              ),
            ],
          ),
        ),
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp16,
            children: [
              for (var index = 0; index < 5; index++)
                Row(
                  spacing: TdSize.sp12,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: td.dl),
                      ),
                    ),
                    const Flexible(
                      child: TdSkeleton(
                        width: 258,
                        height: 10,
                        radius: TdSize.rPill,
                        tone: SkeletonTone.dl,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Failed.
class HabitAgeFailed extends StatelessWidget {
  const HabitAgeFailed({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        HealthMetricsBanner(
          failed: false,
          icon: TdIcons.triangleAlert,
          title: HabitAgeCopy.failedTitle,
          subtitle: HabitAgeCopy.failedSubtitle,
          onRetry: onRetry,
        ),
        const TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: HabitAgeCopy.failedCaption,
              ),
              SizedBox(height: 88, child: _PendingNumber(width: 128)),
            ],
          ),
        ),
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              SizedBox(
                height: 8,
                child: Row(
                  spacing: TdSize.sp4,
                  children: [
                    for (var index = 0; index < 11; index++)
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: td.dl,
                            borderRadius: BorderRadius.circular(TdSize.rXs),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const _Quiet(HabitAgeCopy.nothingToShow),
            ],
          ),
        ),
        const Align(
          alignment: Alignment.centerRight,
          child: TdHandNote(HabitAgeCopy.checkConnection),
        ),
      ],
    );
  }
}

/// Offline: the saved copy under its banner.
class HabitAgeOffline extends StatelessWidget {
  const HabitAgeOffline({
    super.key,
    required this.controller,
    required this.onRetry,
    required this.child,
  });

  final HabitAgeController controller;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = controller.savedCopyClock;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        HealthMetricsBanner(
          failed: false,
          title: HabitAgeCopy.offlineTitle,
          subtitle: clock == null
              ? HabitAgeCopy.savedCopyNote
              : HabitAgeCopy.savedCopy(clock),
          onRetry: onRetry,
        ),
        Opacity(opacity: 0.5, child: child),
      ],
    );
  }
}

class _PendingNumber extends StatelessWidget {
  const _PendingNumber({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        for (var line = 0; line < 2; line++)
          TdSkeleton(
            width: width,
            height: 16,
            radius: TdSize.rPill,
            tone: SkeletonTone.dl,
          ),
      ],
    );
  }
}

class _NextUpdate extends StatelessWidget {
  const _NextUpdate({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.calendarDays, size: 14, color: td.mut),
          Expanded(child: _Quiet(text)),
        ],
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        color: context.td.mut,
      ),
    );
  }
}

class _CaptionRow extends StatelessWidget {
  const _CaptionRow({required this.left, this.right});

  final String left;
  final String? right;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp8,
      children: [
        Text(
          left,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            color: td.mut,
            letterSpacing: TdSize.lsCaps,
          ),
        ),
        if (right case final right?) _Quiet(right),
      ],
    );
  }
}

class _AgeScalePainter extends CustomPainter {
  const _AgeScalePainter({
    required this.track,
    required this.range,
    required this.tick,
    this.start,
    this.end,
    this.you,
  });

  final Color track;
  final Color range;
  final Color tick;
  final double? start;
  final double? end;
  final double? you;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final trackRect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(trackRect, radius),
      Paint()..color = track,
    );
    if (start != null && end != null) {
      final left = size.width * start!;
      final right = size.width * end!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, 0, right, size.height),
          radius,
        ),
        Paint()..color = range,
      );
    }
    if (you != null) {
      final x = size.width * you! - 1;
      canvas.drawRect(
        Rect.fromLTRB(x, -6, x + 2, size.height + 6),
        Paint()..color = tick,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AgeScalePainter old) =>
      old.track != track ||
      old.range != range ||
      old.tick != tick ||
      old.start != start ||
      old.end != end ||
      old.you != you;
}

class _PaceScalePainter extends CustomPainter {
  const _PaceScalePainter({required this.track, required this.tick});

  final Color track;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = track;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      paint,
    );
    final x = size.width / 2 - 1;
    canvas.drawRect(
      Rect.fromLTRB(x, size.height / 2 - 7, x + 2, size.height / 2 + 7),
      Paint()..color = tick,
    );
  }

  @override
  bool shouldRepaint(covariant _PaceScalePainter old) =>
      old.track != track || old.tick != tick;
}

class _EffectTrackPainter extends CustomPainter {
  const _EffectTrackPainter({
    required this.track,
    required this.tick,
    required this.bar,
    required this.years,
    required this.maxYears,
  });

  final Color track;
  final Color tick;
  final Color bar;
  final double? years;
  final double maxYears;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = track,
    );
    final half = size.width / 2;
    final centre = half - 1;
    canvas.drawRect(
      Rect.fromLTRB(centre, -3, centre + 2, size.height + 3),
      Paint()..color = tick,
    );
    if (years == null || years == 0) return;
    final width = (years!.abs() / maxYears * half).clamp(0.0, half);
    final rect = years! < 0
        ? Rect.fromLTRB(half - width, 0, half, size.height)
        : Rect.fromLTRB(half, 0, half + width, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = bar,
    );
  }

  @override
  bool shouldRepaint(covariant _EffectTrackPainter old) =>
      old.track != track ||
      old.tick != tick ||
      old.bar != bar ||
      old.years != years ||
      old.maxYears != maxYears;
}
