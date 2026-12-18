// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_count_dots.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_hero_card.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_ruler.dart';

/// Distance goal: the big kilometre number on its ruler.
class ReadyDistanceHero extends StatelessWidget {
  const ReadyDistanceHero({
    super.key,
    required this.controller,
    this.indoor = false,
  });

  final ReadyController controller;
  final bool indoor;

  @override
  Widget build(BuildContext context) {
    final goalKm = controller.distanceKm;
    final start = (goalKm.round() - 3).clamp(2, 94);
    final labels = [for (var index = 0; index < 7; index++) '${start + index}'];
    final minutes = controller.estimatedMinutes;
    return ReadyHeroCard(
      caption: ReadyCopy.distanceGoal,
      children: [
        ReadyHeroNumber(number: goalKm.toStringAsFixed(1), unit: ReadyCopy.km),
        ReadyRuler(
          min: start.toDouble(),
          max: (start + 6).toDouble(),
          value: goalKm,
          labels: labels,
          onStep: controller.stepDistance,
        ),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: ReadyCopy.halfwayAndGoal(controller.distanceM),
        ),
        if (indoor)
          const ReadyHeroLine(
            icon: TdIcons.footprints,
            text: ReadyCopy.distanceFromSteps,
          )
        else if (minutes != null)
          ReadyHeroLine(
            icon: TdIcons.timer,
            text: ReadyCopy.aboutPace(minutes),
          ),
      ],
    );
  }
}

/// Time goal: the big minute number on its ruler.
class ReadyTimeHero extends StatelessWidget {
  const ReadyTimeHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return _MinutesHero(
      controller: controller,
      caption: ReadyCopy.timeGoal,
      minutes: controller.timeMinutes,
      step: 10,
      endFirst: true,
      endIcon: TdIcons.clock,
      buzz: ReadyCopy.buzzHalfway,
      onStep: controller.stepTimeMinutes,
    );
  }
}

/// Mind and body time goal: the same ruler with five-minute labels.
class ReadyMindHero extends StatelessWidget {
  const ReadyMindHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return _MinutesHero(
      controller: controller,
      caption: ReadyCopy.timeGoal,
      minutes: controller.mindMinutes,
      step: 5,
      endFirst: false,
      endIcon: TdIcons.timer,
      buzz: ReadyCopy.oneBuzzEnd,
      onStep: controller.stepMindMinutes,
    );
  }
}

class _MinutesHero extends StatelessWidget {
  const _MinutesHero({
    required this.controller,
    required this.caption,
    required this.minutes,
    required this.step,
    required this.endFirst,
    required this.endIcon,
    required this.buzz,
    required this.onStep,
  });

  final ReadyController controller;
  final String caption;
  final int minutes;
  final int step;
  final bool endFirst;
  final IconData endIcon;
  final String buzz;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final start = ((minutes ~/ step - 3) * step).clamp(0, 1000);
    final labels = [
      for (var index = 0; index < 7; index++) '${start + index * step}',
    ];
    final endsAt = controller.endsAt;
    final endLine = endsAt == null
        ? null
        : ReadyHeroLine(
            icon: endIcon,
            text: ReadyCopy.endsAbout(formatChartTime(endsAt)),
          );
    return ReadyHeroCard(
      caption: caption,
      children: [
        ReadyHeroNumber(number: '$minutes', unit: ReadyCopy.min),
        ReadyRuler(
          min: start.toDouble(),
          max: (start + step * 6).toDouble(),
          value: minutes.toDouble(),
          labels: labels,
          onStep: onStep,
        ),
        if (endFirst && endLine != null) endLine,
        ReadyHeroLine(icon: TdIcons.vibrate, text: buzz),
        if (!endFirst && endLine != null) endLine,
      ],
    );
  }
}

/// Heart-rate zone goal: the zone span and the five zone tiles.
class ReadyZoneHero extends StatelessWidget {
  const ReadyZoneHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    // The ranges come from the shared HR zones provider, so this card listens
    // to it directly; ReadyView's Obx only sees the state getters.
    return Obx(() {
      final low = controller.zoneLow;
      final high = controller.zoneHigh;
      final lowRange = controller.zoneRange(low);
      final highRange = controller.zoneRange(high);
      return ReadyHeroCard(
        caption: ReadyCopy.zoneGoal,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            const _ZonesHeadPill(label: ReadyCopy.yourZones),
            _ZonesHeadPill(
              label: ReadyCopy.edit,
              onTap: controller.editZones,
            ),
          ],
        ),
        children: [
          ReadyHeroNumber(
            number: '$low${ReadyCopy.rangeSeparator}$high',
            unit: ReadyCopy.zones,
          ),
          SizedBox(
            height: 50,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                for (var zone = 1; zone <= 5; zone++)
                  Expanded(
                    child: _ZoneTile(
                      zone: zone,
                      selected: zone >= low && zone <= high,
                      range: controller.zoneRange(zone),
                    ),
                  ),
              ],
            ),
          ),
          if (lowRange != null && highRange != null)
            ReadyHeroLine(
              icon: TdIcons.heart,
              text: ReadyCopy.keepBpm(lowRange.low, highRange.high),
            ),
          const ReadyHeroLine(icon: TdIcons.vibrate, text: ReadyCopy.buzzDrift),
        ],
      );
    });
  }
}

/// A pill in the zone goal card's heading: the read-only "Your zones" label
/// and the Edit entry that opens the HR zones screen.
class _ZonesHeadPill extends StatelessWidget {
  const _ZonesHeadPill({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final pill = Container(
      height: 23,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: colors.ink,
          height: 15 / TdSize.fsSm,
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) return pill;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: pill,
    );
  }
}

class _ZoneTile extends StatelessWidget {
  const _ZoneTile({
    required this.zone,
    required this.selected,
    required this.range,
  });

  final int zone;
  final bool selected;
  final ({int low, int high})? range;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final ink = selected ? colors.onac : colors.ink;
    final sub = selected ? colors.onac : colors.mut;
    return Container(
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? colors.ac : colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp2,
        children: [
          Text(
            ReadyCopy.zoneName(zone),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              color: ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
          if (range != null)
            Text(
              ReadyCopy.zoneRange(range!.low, range!.high, open: zone == 5),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: sub,
                height: 13 / TdSize.fsXs,
              ),
            ),
        ],
      ),
    );
  }
}

/// Interval goal: the rep count, the rep dots and the total.
class ReadyIntervalHero extends StatelessWidget {
  const ReadyIntervalHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final reps = controller.intervalReps;
    final meters = controller.intervalRepDistanceM;
    final seconds = controller.intervalRepSec;
    final unit = meters != null
        ? '${ReadyCopy.times} $meters m'
        : seconds != null
        ? '${ReadyCopy.times} $seconds ${ReadyCopy.seconds}'
        : ReadyCopy.empty;
    final total = meters == null
        ? null
        : ((meters * reps) / 1000).toStringAsFixed(
            (meters * reps) % 1000 == 0 ? 0 : 1,
          );
    return ReadyHeroCard(
      caption: ReadyCopy.intervalGoal,
      children: [
        ReadyHeroNumber(number: '$reps', unit: unit),
        ReadyCountDots(count: reps, gap: TdSize.sp6, dashWidth: 14),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: total == null
              ? ReadyCopy.buzzEachRepOnly
              : ReadyCopy.buzzEachRep(total),
        ),
      ],
    );
  }
}

/// Strength plan: the set count, its dots and the time the plan ends.
class ReadyStrengthHero extends StatelessWidget {
  const ReadyStrengthHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final endsAt = controller.endsAt;
    return ReadyHeroCard(
      caption: ReadyCopy.strengthGoal,
      children: [
        ReadyHeroNumber(
          number: '${controller.strengthSets}',
          unit: ReadyCopy.sets,
        ),
        ReadyCountDots(
          count: controller.strengthSets,
          gap: TdSize.sp6,
          dashWidth: 22,
        ),
        if (endsAt != null)
          ReadyHeroLine(
            icon: TdIcons.timer,
            text: '${ReadyCopy.endsNear} ${formatChartTime(endsAt)}',
          ),
      ],
    );
  }
}

/// HIIT timed: the round count, the preset chips and the work line.
class ReadyHiitTimedHero extends StatelessWidget {
  const ReadyHiitTimedHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final preset = controller.setup.value.hiitPreset;
    final duration = controller.plannedDurationSec ?? 0;
    return ReadyHeroCard(
      caption: ReadyCopy.timedGoal,
      children: [
        ReadyHeroNumber(
          number: '${controller.hiitRounds}',
          unit: ReadyCopy.rounds,
        ),
        SizedBox(
          height: 33,
          child: Row(
            spacing: TdSize.sp6,
            children: [
              for (final option in controller.hiitPresets)
                _PresetChip(
                  label: ReadyCopy.hiitPresetLabel(option),
                  selected: preset == option,
                  onTap: () => controller.setHiitPreset(option),
                ),
            ],
          ),
        ),
        ReadyCountDots(
          count: controller.hiitRounds,
          dotSize: 18,
          gap: TdSize.sp5,
          dashWidth: 6,
        ),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: ReadyCopy.timedLine(
            controller.hiitWorkSec,
            controller.hiitRestSec,
            duration,
          ),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: selected ? null : onTap,
      child: Container(
        height: 33,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ac : colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.onac : colors.ink,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    );
  }
}

/// HIIT every minute: the round count and the round clock.
class ReadyHiitEveryMinuteHero extends StatelessWidget {
  const ReadyHiitEveryMinuteHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return ReadyHeroCard(
      caption: ReadyCopy.everyMinuteGoal,
      children: [
        ReadyHeroNumber(
          number: '${controller.hiitRounds}',
          unit: ReadyCopy.rounds,
        ),
        ReadyCountDots(
          count: controller.hiitRounds,
          dotSize: 18,
          gap: TdSize.sp7,
          showDashes: false,
        ),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: ReadyCopy.newRoundEvery(
            formatClockDuration(controller.hiitRoundEverySec),
          ),
        ),
      ],
    );
  }
}

/// Game periods: the period count and how the strap marks them.
class ReadyGameHero extends StatelessWidget {
  const ReadyGameHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final split = controller.setup.value.gameSplit ?? PeriodSplit.halves;
    return ReadyHeroCard(
      caption: ReadyCopy.gameGoal,
      children: [
        ReadyHeroNumber(
          number: '${controller.periodCount}',
          unit: ReadyCopy.gamePeriodsUnit(controller.gamePeriodMin),
        ),
        ReadyCountDots(
          count: controller.periodCount,
          dotSize: 22,
          gap: TdSize.sp6,
          dashWidth: 48,
        ),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: ReadyCopy.strapBuzzes(split),
        ),
      ],
    );
  }
}

/// No goal: a free session that counts up until the user stops it.
class ReadyNoGoalHero extends StatelessWidget {
  const ReadyNoGoalHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ReadyHeroCard(
      caption: ReadyCopy.noGoal,
      trailing: Text(
        ReadyCopy.countsUp,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwRegular,
          color: colors.mut,
          height: 14 / TdSize.fsCaption,
        ),
      ),
      children: [
        SizedBox(
          height: 64,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              ReadyCopy.justRun,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsDisplaySm,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                letterSpacing: -2.88,
                height: 1,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
        ),
        const ReadyHeroLine(icon: TdIcons.timer, text: ReadyCopy.endsWhenStop),
      ],
    );
  }
}
