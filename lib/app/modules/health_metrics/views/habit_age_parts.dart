// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/habit_age_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';

/// The page's back bar: back, the title, and the info sheet.
class HabitAgeBackBar extends StatelessWidget {
  const HabitAgeBackBar({super.key, required this.onInfo});

  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: Get.back),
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
          TdIconButton(icon: TdIcons.info, iconSize: 17, onPressed: onInfo),
        ],
      ),
    );
  }
}

/// 00 estimate: the age, its likely range on the age scale, and the pace card.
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
    final weekStart = controller.habitAge.value?.weekStart;
    final updated = HabitAgeCopy.lastUpdate(weekStart);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: updated == null ? null : HabitAgeCopy.updated(updated),
              ),
              SizedBox(
                height: 91,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp6,
                  children: [
                    Text(
                      '${controller.age?.round() ?? ''}',
                      style: _heroStyle(context, context.td.ink),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        HabitAgeCopy.unit,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsTitleSm,
                          fontWeight: TdWeight.fwSemibold,
                          color: context.td.mut,
                          height: 20 / TdSize.fsTitleSm,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TdPill(
                      label: HabitAgeCopy.likelyRange(
                        controller.low,
                        controller.high,
                      ),
                      size: PillSize.action,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 50,
                child: HabitAgeAgeScale(
                  age: controller.age,
                  low: controller.low,
                  high: controller.high,
                  realAge: controller.realAge,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TdHandNote(
                  offline
                      ? HabitAgeCopy.savedCopyNote
                      : controller.note ?? HabitAgeCopy.estimateNote,
                ),
              ),
            ],
          ),
        ),
        HabitAgePaceCard(controller: controller),
        if (controller.nextUpdate != null)
          _NextUpdate(nextUpdate: controller.nextUpdate!),
      ],
    );
  }

  static TextStyle _heroStyle(BuildContext context, Color color) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsHero,
    fontWeight: TdWeight.fwBold,
    color: color,
    letterSpacing: -2,
    height: 91 / TdSize.fsHero,
  );
}

/// The habits behind the estimate, 01.
class HabitAgeHabits extends StatelessWidget {
  const HabitAgeHabits({super.key, required this.controller});

  final HabitAgeController controller;

  @override
  Widget build(BuildContext context) {
    final habits = controller.habits;
    return _Card(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CaptionRow(
            left: HabitAgeCopy.habitsCaption,
            right: HabitAgeCopy.habitsWindow,
          ),
          for (final habit in habits) HabitAgeHabitRow(habit: habit),
        ],
      ),
    );
  }
}

/// One habit row: its icon and name, the input behind it, the effect and the
/// younger/older bar on the shared scale.
class HabitAgeHabitRow extends StatelessWidget {
  const HabitAgeHabitRow({super.key, required this.habit});

  final HabitAgeHabit habit;

  static const double _maxYears = 1.5;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final effect = habit.effectYears;
    final right = HabitAgeCopy.habitEffect(effect);
    return SizedBox(
      height: 71,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: TdSize.sp11),
          SizedBox(
            height: 34,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Icon(_icon(habit.key), size: 18, color: td.acx),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        habit.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.ink,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                      if (habit.input != null)
                        Text(
                          habit.input!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsSm,
                            fontWeight: TdWeight.fwRegular,
                            color: td.mut,
                            height: 15 / TdSize.fsSm,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  right,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: effect == null || effect == 0 ? td.mut : td.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp7),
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
    'rhr' || 'resting_hr' || 'resting_heart_rate' => TdIcons.heart,
    'sleep' => TdIcons.bed,
    _ => TdIcons.activity,
  };
}

/// The likely range and the user's age on a scale from eight years either side
/// of their age.
class HabitAgeAgeScale extends StatelessWidget {
  const HabitAgeAgeScale({
    super.key,
    this.age,
    this.low,
    this.high,
    this.realAge,
  });

  final double? age;
  final double? low;
  final double? high;
  final int? realAge;

  static const double _halfSpan = 8;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final centre = realAge?.toDouble() ?? age;
    final fraction = centre == null ? null : _fraction(low, centre);
    final end = centre == null ? null : _fraction(high, centre);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: TdSize.sp10,
          height: TdSize.sp10,
          left: 0,
          right: 0,
          child: CustomPaint(
            painter: _AgeScalePainter(
              track: td.well,
              range: td.ac,
              tick: td.ink,
              start: fraction,
              end: end,
              you: realAge == null ? null : 0.5,
            ),
          ),
        ),
        if (realAge != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: TdSize.sp5,
            child: Center(
              child: Text(
                HabitAgeCopy.youAge(realAge),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static double? _fraction(double? value, double centre) {
    if (value == null) return null;
    return ((value - (centre - _halfSpan)) / (_halfSpan * 2)).clamp(0.0, 1.0);
  }
}

/// Pace of aging: the marker on the fixed −1x to 3x scale.
class HabitAgePaceCard extends StatelessWidget {
  const HabitAgePaceCard({super.key, required this.controller});

  final HabitAgeController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final pace = controller.pace;
    final word = switch (controller.paceWord) {
      HabitAgePace.slower => HabitAgeCopy.paceSlower,
      HabitAgePace.same => HabitAgeCopy.paceSame,
      HabitAgePace.faster => HabitAgeCopy.paceFaster,
      null => HabitAgeCopy.paceSame,
    };
    final note = switch (controller.paceWord) {
      HabitAgePace.faster => HabitAgeCopy.paceNoteFaster,
      HabitAgePace.same => HabitAgeCopy.paceNoteSame,
      HabitAgePace.slower || null => HabitAgeCopy.paceNoteSlower,
    };
    final fraction = pace == null ? 0.5 : ((pace + 1) / 4).clamp(0.0, 1.0);
    return _Card(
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
          _CaptionRow(
            left: HabitAgeCopy.paceCaption,
            right: HabitAgeCopy.pace(word, pace),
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
          SizedBox(
            height: 14,
            child: Row(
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
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            note,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// 02 building: the real age for now, and the wear dots still to fill.
class HabitAgeBuilding extends StatelessWidget {
  const HabitAgeBuilding({super.key, required this.controller});

  final HabitAgeController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final worn = controller.wornDays;
    final next = controller.nextUpdate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: next == null ? null : HabitAgeCopy.firstEstimate(next),
              ),
              SizedBox(
                height: 91,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp6,
                  children: [
                    Text(
                      '${controller.realAge ?? ''}',
                      style: HabitAgeEstimate._heroStyle(context, td.dim),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        HabitAgeCopy.unit,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsTitleSm,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.mut,
                          height: 20 / TdSize.fsTitleSm,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 32,
                child: Row(
                  spacing: TdSize.sp8,
                  children: [
                    TdPill(
                      label: HabitAgeCopy.buildingChip,
                      size: PillSize.action,
                      tone: PillTone.well,
                      fillColor: Colors.transparent,
                      labelColor: td.mut,
                    ),
                    const Spacer(),
                    if (controller.note != null) TdHandNote(controller.note!),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (worn != null)
          _Card(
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
                _CaptionRow(
                  left: HabitAgeCopy.wearCaption,
                  right: HabitAgeCopy.wearCount(worn.n, worn.of),
                ),
                _WearDots(dots: controller.wornDots),
                Text(
                  HabitAgeCopy.wearNeeds,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WearDots extends StatelessWidget {
  const _WearDots({required this.dots});

  final List<bool> dots;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final worn = dots.where((done) => done).length;
    final rows = <List<int>>[];
    for (var start = 0; start < dots.length; start += 10) {
      rows.add([
        for (
          var index = start;
          index < dots.length && index < start + 10;
          index++
        )
          index,
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        for (final row in rows)
          SizedBox(
            height: 20,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                for (final index in row)
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: !dots[index]
                          ? null
                          : index == worn - 1
                          ? td.ac
                          : td.dg,
                      border: dots[index]
                          ? null
                          : Border.all(color: td.dl, width: 1.5),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 03 not enough data: the withheld number and the coverage behind it.
class HabitAgeNotEnoughData extends StatelessWidget {
  const HabitAgeNotEnoughData({super.key, required this.controller});

  final HabitAgeController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final weekStart = controller.habitAge.value?.weekStart;
    final missing = controller.missingHabits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              _CaptionRow(
                left: HabitAgeCopy.caption,
                right: weekStart == null ? null : HabitAgeCopy.last(weekStart),
              ),
              SizedBox(
                height: 88,
                child: Row(
                  children: [
                    const SizedBox(width: 80, child: _PendingNumber(width: 80)),
                    const Spacer(),
                    TdPill(
                      label: HabitAgeCopy.notEnoughDataChip,
                      icon: TdIcons.watch,
                      size: PillSize.action,
                      tone: PillTone.well,
                      fillColor: Colors.transparent,
                      labelColor: td.mut,
                    ),
                  ],
                ),
              ),
              if (controller.note != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TdHandNote(controller.note!),
                ),
            ],
          ),
        ),
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp16,
            TdSize.sp20,
            TdSize.sp10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp2,
            children: [
              const _CaptionRow(left: HabitAgeCopy.missingCaption),
              for (var index = 0; index < missing.length; index++)
                _InfoRow(
                  icon: TdIcons.heartPulse,
                  label: missing[index].label,
                  value: missing[index].reason ?? '',
                  first: index == 0,
                ),
              if (controller.fullDays != null)
                _InfoRow(
                  icon: TdIcons.watch,
                  label: HabitAgeCopy.fullDaysLabel,
                  value: HabitAgeCopy.coverage(
                    controller.fullDays!.n,
                    controller.fullDays!.of,
                  ),
                  first: missing.isEmpty,
                ),
              if (controller.sleepNights != null)
                _InfoRow(
                  icon: TdIcons.moon,
                  label: HabitAgeCopy.sleepNightsLabel,
                  value: HabitAgeCopy.coverage(
                    controller.sleepNights!.n,
                    controller.sleepNights!.of,
                  ),
                  first: missing.isEmpty && controller.fullDays == null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 04 needs profile: the two quick adds, and the button to the profile.
class HabitAgeNeedsProfile extends StatelessWidget {
  const HabitAgeNeedsProfile({
    super.key,
    required this.controller,
    required this.onOpenProfile,
  });

  final HabitAgeController controller;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              const _CaptionRow(left: HabitAgeCopy.caption),
              SizedBox(
                height: 88,
                child: Row(
                  children: [
                    const SizedBox(width: 80, child: _PendingNumber(width: 80)),
                    const Spacer(),
                    TdPill(
                      label: HabitAgeCopy.needsProfileChip,
                      icon: TdIcons.user,
                      size: PillSize.action,
                      tone: PillTone.well,
                      fillColor: Colors.transparent,
                      labelColor: td.mut,
                    ),
                  ],
                ),
              ),
              if (controller.note != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TdHandNote(controller.note!),
                ),
            ],
          ),
        ),
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp16,
            TdSize.sp20,
            TdSize.sp12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp2,
            children: [
              const _CaptionRow(left: HabitAgeCopy.profileCaption),
              // A field the profile already has is not offered again; while
              // the profile read has not answered, both rows stay as static
              // context with no Add.
              if (controller.profile.value?.birthDate == null)
                _ProfileRow(
                  icon: TdIcons.calendar,
                  label: HabitAgeCopy.birthDateLabel,
                  onAdd: controller.missingProfileFieldCount == null
                      ? null
                      : onOpenProfile,
                  first: true,
                ),
              if (controller.profile.value?.sex == null)
                _ProfileRow(
                  icon: TdIcons.user,
                  label: HabitAgeCopy.sexLabel,
                  onAdd: controller.missingProfileFieldCount == null
                      ? null
                      : onOpenProfile,
                  first: controller.profile.value?.birthDate != null,
                ),
              Text(
                HabitAgeCopy.profileAges,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
        ),
        TdButton(
          label: HabitAgeCopy.openProfile,
          icon: TdIcons.user,
          onPressed: onOpenProfile,
        ),
      ],
    );
  }
}

/// 06 loading.
class HabitAgeLoading extends StatelessWidget {
  const HabitAgeLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const _Card(
          padding: EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              _Skeleton(width: 120, height: 16),
              _Skeleton(width: 128, height: 58),
              _Skeleton(width: 288, height: 10),
              _Skeleton(width: 200, height: 10),
            ],
          ),
        ),
        _Card(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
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
                    const Flexible(child: _Skeleton(width: 258, height: 10)),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 07 failed.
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
        const _Card(
          padding: EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp18,
            TdSize.sp20,
            TdSize.sp18,
          ),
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
        _Card(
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
              Text(
                HabitAgeCopy.nothingToShow,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                  height: 18 / TdSize.fsBody,
                ),
              ),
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

/// 08 offline: the same estimate over a saved copy.
class HabitAgeOffline extends StatelessWidget {
  const HabitAgeOffline({
    super.key,
    required this.controller,
    required this.onRetry,
  });

  final HabitAgeController controller;
  final VoidCallback onRetry;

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
        Opacity(
          opacity: 0.5,
          child: HabitAgeEstimate(controller: controller, offline: true),
        ),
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
        _Skeleton(width: width, height: 16),
        _Skeleton(width: width, height: 16),
      ],
    );
  }
}

class _NextUpdate extends StatelessWidget {
  const _NextUpdate({required this.nextUpdate});

  final String nextUpdate;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.calendarDays, size: 14, color: td.mut),
          Text(
            HabitAgeCopy.nextUpdate(nextUpdate),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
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
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            left,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          if (right != null)
            Text(
              right!,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.first = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 44,
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: td.line)),
            ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: td.acx),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: td.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              height: 18 / TdSize.fsBody,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.onAdd,
    this.first = false,
  });

  final IconData icon;
  final String label;

  /// The Add action; null draws the row as static context.
  final VoidCallback? onAdd;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 51,
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: td.line)),
            ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 20, color: td.acx),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: td.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ),
          if (onAdd != null)
            TdPill(label: HabitAgeCopy.addLabel, onTap: onAdd),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: child,
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.dl,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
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
