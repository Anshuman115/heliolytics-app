// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_hero_card.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_ruler.dart';

/// Distance goal: the big kilometre number on its ruler.
class ReadyDistanceHero extends StatelessWidget {
  const ReadyDistanceHero({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final goalKm = controller.distanceKm;
    final start = (goalKm.round() - 3).clamp(2, 94);
    final labels = [for (var index = 0; index < 7; index++) '${start + index}'];
    final minutes = controller.estimatedMinutes;
    return ReadyHeroCard(
      caption: ReadyCopy.distanceGoal,
      trailing: const ReadyHeroEdit(),
      children: [
        ReadyHeroNumber(number: goalKm.toStringAsFixed(1), unit: ReadyCopy.km),
        ReadyRuler(
          min: start.toDouble(),
          max: (start + 6).toDouble(),
          value: goalKm,
          labels: labels,
        ),
        ReadyHeroLine(
          icon: TdIcons.vibrate,
          text: ReadyCopy.halfwayAndGoal(controller.distanceM),
        ),
        if (minutes != null)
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
    final minutes = controller.timeMinutes;
    final start = ((minutes ~/ 10 - 3) * 10).clamp(0, 1000);
    final labels = [
      for (var index = 0; index < 7; index++) '${start + index * 10}',
    ];
    final endsAt = controller.endsAt;
    return ReadyHeroCard(
      caption: ReadyCopy.timeGoal,
      trailing: const ReadyHeroEdit(),
      children: [
        ReadyHeroNumber(number: '$minutes', unit: ReadyCopy.min),
        ReadyRuler(
          min: start.toDouble(),
          max: (start + 60).toDouble(),
          value: minutes.toDouble(),
          labels: labels,
        ),
        if (endsAt != null)
          ReadyHeroLine(
            icon: TdIcons.clock,
            text: ReadyCopy.endsAbout(formatChartTime(endsAt)),
          ),
        const ReadyHeroLine(icon: TdIcons.vibrate, text: ReadyCopy.buzzHalfway),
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
    final low = controller.zoneLow;
    final high = controller.zoneHigh;
    final lowRange = controller.zoneRange(low);
    final highRange = controller.zoneRange(high);
    return ReadyHeroCard(
      caption: ReadyCopy.zoneGoal,
      trailing: const _YourZonesPill(),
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
        ReadyHeroLine(
          icon: TdIcons.heart,
          text: ReadyCopy.keepBpm(lowRange.low, highRange.high),
        ),
        const ReadyHeroLine(icon: TdIcons.vibrate, text: ReadyCopy.buzzDrift),
      ],
    );
  }
}

class _YourZonesPill extends StatelessWidget {
  const _YourZonesPill();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 23,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        ReadyCopy.yourZones,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: colors.ink,
          height: 15 / TdSize.fsSm,
        ),
      ),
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
  final ({int low, int high}) range;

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
          Text(
            ReadyCopy.zoneRange(range.low, range.high, open: zone == 5),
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
    final colors = context.td;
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
      trailing: const ReadyHeroEdit(),
      children: [
        ReadyHeroNumber(number: '$reps', unit: unit),
        SizedBox(
          height: 20,
          child: Row(
            spacing: TdSize.sp6,
            children: [
              for (var index = 0; index < reps; index++) ...[
                if (index > 0)
                  Container(
                    width: 14,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.df,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: colors.dg,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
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
