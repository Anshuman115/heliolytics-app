// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/activity_origin_copy.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/route_painter.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_bar.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_charts.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_hero.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_hr_card.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_parts.dart';

/// The calories tile: an estimate carries `~380` over `est.`.
WorkoutStat _kcalStat(WorkoutSummaryController controller) => WorkoutStat(
  label: WorkoutSummaryCopy.kcal,
  value: controller.calories == null
      ? WorkoutSummaryCopy.noValue
      : WorkoutSummaryCopy.caloriesText(
          controller.calories!,
          estimated: controller.caloriesEstimated,
        ),
  unit: controller.calories == null
      ? WorkoutSummaryCopy.kcalUnit
      : WorkoutSummaryCopy.caloriesUnit(
          estimated: controller.caloriesEstimated,
        ),
  missing: controller.calories == null,
);

WorkoutStat _stepsStat(WorkoutSummaryController controller) => WorkoutStat(
  label: WorkoutSummaryCopy.steps,
  value: WorkoutSummaryCopy.count(controller.steps!),
  unit: WorkoutSummaryCopy.stepsUnit,
);

WorkoutStat _recoveryStat(WorkoutSummaryController controller) => WorkoutStat(
  label: WorkoutSummaryCopy.timeToRecover,
  value: WorkoutSummaryCopy.hoursText(controller.recoveryHours!),
);

WorkoutDropCard _dropCard(WorkoutSummaryController controller) =>
    WorkoutDropCard(
      drop: controller.hrDropBpm,
      label: controller.hrDropLabel,
    );

/// The served intensity word as OpenPencil's chip: it names the run header and the
/// first hero pill of a set-based or interval workout.
TdPill? _intensityPill(WorkoutSummaryController controller, IconData icon) {
  final label = controller.intensityLabel;
  return label == null ? null : TdPill(label: label, icon: icon);
}

/// Everything under the page's top bar: the banner, the activity header and
/// the cards OpenPencil draws for the state.
class WorkoutSummaryContent extends StatelessWidget {
  const WorkoutSummaryContent({
    super.key,
    required this.controller,
    required this.state,
    this.note,
    this.workoutNote,
  });

  final WorkoutSummaryController controller;
  final WorkoutSummaryState state;

  /// The day's handwritten note for this state, when the server sent one.
  final String? note;

  /// The server's handwritten line for this workout.
  final String? workoutNote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        if (state == WorkoutSummaryState.saving ||
            state == WorkoutSummaryState.notSaved) ...[
          if (state == WorkoutSummaryState.notSaved)
            Obx(
              () => WorkoutNotSavedBanner(
                onRetry: controller.retryUpload,
                retrying: controller.retrying,
                error: controller.retryError,
              ),
            ),
          WorkoutSummaryHeader(
            title: controller.sportName,
            span: _span(controller),
            sportType: controller.sportType,
            sportId: controller.sportId,
          ),
          _RunCards(controller: controller, serverCards: false),
        ] else if (state == WorkoutSummaryState.offline) ...[
          WorkoutOfflineBanner(onRetry: controller.load),
          WorkoutSummaryHeader(
            title: controller.sportName,
            span: _span(controller),
            sportType: controller.sportType,
            sportId: controller.sportId,
            chip: _intensityPill(controller, TdIcons.activity),
          ),
          _RunCards(controller: controller),
        ] else if (state == WorkoutSummaryState.noHrReadings) ...[
          _NoHeartRateBanner(subtitle: controller.origin.noHrBanner),
          WorkoutSummaryHeader(
            title: controller.sportName,
            span: _span(controller),
            sportType: controller.sportType,
            sportId: controller.sportId,
            chip:
                controller.origin.isStrap &&
                    controller.sportFamily == SportFamily.distance
                ? const WorkoutPaceOnlyChip()
                : null,
          ),
          _RunCards(controller: controller),
        ] else ...[
          WorkoutSummaryHeader(
            title: controller.sportName,
            span: _span(controller),
            sportType: controller.sportType,
            sportId: controller.sportId,
            chip: state == WorkoutSummaryState.run
                ? _intensityPill(controller, TdIcons.activity)
                : null,
          ),
          switch (state) {
            WorkoutSummaryState.run => _RunCards(controller: controller),
            WorkoutSummaryState.strength => _StrengthCards(
              controller: controller,
            ),
            WorkoutSummaryState.hiitRounds => _HiitCards(
              controller: controller,
            ),
            WorkoutSummaryState.mind => _MindCards(controller: controller),
            WorkoutSummaryState.timeToRecover => _RecoveryCards(
              controller: controller,
            ),
            WorkoutSummaryState.loadInfo => _LoadCards(controller: controller),
            WorkoutSummaryState.loading ||
            WorkoutSummaryState.failed ||
            WorkoutSummaryState.offline ||
            WorkoutSummaryState.saving ||
            WorkoutSummaryState.notSaved ||
            WorkoutSummaryState.noHrReadings => const SizedBox.shrink(),
          },
        ],
        if (note != null) TdHandNote(note!),
        if (workoutNote != null) TdHandNote(workoutNote!),
      ],
    );
  }

  static String _span(WorkoutSummaryController controller) {
    final start = controller.startedAt;
    final end = controller.endedAt;
    if (start == null || end == null) return '';
    final word = controller.origin.summaryWord;
    if (word != null) {
      return '$word${WorkoutSummaryCopy.separator}'
          '${WorkoutSummaryCopy.timeRange(start, end)}';
    }
    return WorkoutSummaryCopy.spanText(
      startedAt: start,
      endedAt: end,
      now: controller.now,
    );
  }
}

/// The banner that stands in for a heart rate the strap did not record.
class _NoHeartRateBanner extends StatelessWidget {
  const _NoHeartRateBanner({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return TdBanner(
      icon: TdIcons.heartOff,
      title: WorkoutSummaryCopy.noHeartRate,
      subtitle: subtitle,
    );
  }
}

/// The distance and duration cards of a run, shared by the offline frame.
/// The not-saved frame keeps only the cards the phone copy can fill, so the
/// server-only Drop, Load and Vs cards are left out.
class _RunCards extends StatelessWidget {
  const _RunCards({required this.controller, this.serverCards = true});

  final WorkoutSummaryController controller;

  /// False on the not-saved frame, which drops the server-only cards.
  final bool serverCards;

  @override
  Widget build(BuildContext context) {
    final distanceFamily = controller.sportFamily == SportFamily.distance;
    final distance = controller.distanceM;
    final duration = controller.durationSec;
    final avgHr = controller.avgHr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        if (distanceFamily)
          WorkoutHero(
            caption: WorkoutSummaryCopy.distance,
            value: distance == null
                ? WorkoutSummaryCopy.dash
                : WorkoutSummaryCopy.distanceKm(distance),
            unit: distanceUnitLabel(),
            sideCaption: WorkoutSummaryCopy.duration,
            sideValue: duration == null
                ? WorkoutSummaryCopy.dash
                : WorkoutSummaryCopy.durationText(duration),
          )
        else
          WorkoutHero(
            caption: WorkoutSummaryCopy.avgHr,
            value: avgHr == null ? WorkoutSummaryCopy.noValue : '$avgHr',
            unit: WorkoutSummaryCopy.bpm,
            sideCaption: WorkoutSummaryCopy.duration,
            sideValue: duration == null
                ? WorkoutSummaryCopy.dash
                : WorkoutSummaryCopy.durationText(duration),
          ),
        if (serverCards)
          WorkoutDropCard(
            drop: controller.hrDropBpm,
            label: controller.hrDropLabel,
          ),
        WorkoutHrCard(controller: controller),
        if (distanceFamily) WorkoutSplitsCard(controller: controller),
        if (distanceFamily) WorkoutRouteCard(controller: controller),
        if (serverCards) WorkoutLoadCard(controller: controller),
        WorkoutZonesCard(controller: controller),
        if (serverCards) WorkoutVsCard(controller: controller),
        WorkoutKeyStats(
          stats: [
            _kcalStat(controller),
            WorkoutStat(
              label: WorkoutSummaryCopy.peak,
              value: controller.maxHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.maxHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.maxHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.steps,
              value: controller.steps == null
                  ? WorkoutSummaryCopy.noValue
                  : WorkoutSummaryCopy.count(controller.steps!),
              unit: WorkoutSummaryCopy.stepsUnit,
              missing: controller.steps == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.statClimb,
              value: controller.elevationGainM == null
                  ? WorkoutSummaryCopy.noValue
                  : '${controller.elevationGainM}',
              unit: WorkoutSummaryCopy.climbUnit,
              missing: controller.elevationGainM == null,
            ),
          ],
        ),
      ],
    );
  }
}

/// The heart rate drop: the number, the server's word and the trace.
class WorkoutDropCard extends StatelessWidget {
  const WorkoutDropCard({super.key, required this.drop, this.label});

  /// Beats per minute the heart rate fell in the first minute; null draws the
  /// no-reading placeholder.
  final int? drop;

  /// The server's word for the drop, shown beside the number.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final drop = this.drop;
    final label = this.label;
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        const WorkoutCardHead(caption: WorkoutSummaryCopy.heartRateDrop),
        if (drop == null)
          const WorkoutPlaceholder(
            icon: TdIcons.heartOff,
            text: WorkoutSummaryCopy.noHeartRateAfter,
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp8,
            children: [
              Text(
                WorkoutSummaryCopy.dropValue(drop),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum46,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  letterSpacing: -2,
                  height: 59 / TdSize.fsNum46,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: TdSize.sp8,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: TdSize.sp6),
                      child: WorkoutCaption.plain(
                        WorkoutSummaryCopy.bpmInOneMinute,
                      ),
                    ),
                    if (label != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: TdSize.sp14),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: TdPill(
                            label: label,
                            icon: TdIcons.trendingDown,
                            tone: PillTone.accent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const WorkoutDropChart(),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WorkoutTinyCaps(WorkoutSummaryCopy.minuteBefore),
              WorkoutTinyCaps(WorkoutSummaryCopy.end),
              WorkoutTinyCaps(WorkoutSummaryCopy.minutesAfter),
            ],
          ),
        ],
      ],
    );
  }
}

/// The per-kilometre splits and the climb.
class WorkoutSplitsCard extends StatelessWidget {
  const WorkoutSplitsCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final splits = [...?controller.splits];
    if (splits.isEmpty) return const SizedBox.shrink();
    splits.sort((a, b) => a.km.compareTo(b.km));
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.splits,
          trailing: controller.elevationGainM == null
              ? null
              : WorkoutHeadValue(
                  '${WorkoutSummaryCopy.climb} '
                  '${controller.elevationGainM} m',
                ),
        ),
        WorkoutSplitBars(
          splits: [for (final split in splits) split.sec],
          zones: [for (final split in splits) split.zone],
        ),
      ],
    );
  }
}

/// The load, its usual mark, the training effect and the recovery tiles.
class WorkoutLoadCard extends StatelessWidget {
  const WorkoutLoadCard({
    super.key,
    required this.controller,
    this.showRecovery = true,
  });

  final WorkoutSummaryController controller;

  /// The recovery view moves the hours into the hero, so its card drops the
  /// recovery tile.
  final bool showRecovery;

  @override
  Widget build(BuildContext context) {
    final load = controller.trainingLoad;
    final usual = controller.loadUsual;
    if (load == null) {
      return WorkoutCard(
        gap: TdSize.sp6,
        children: [
          WorkoutCardHead(
            caption: WorkoutSummaryCopy.load,
            trailing: WorkoutInfoButton(onTap: controller.openLoadInfo),
          ),
          const WorkoutPlaceholder(
            icon: TdIcons.heartOff,
            text: WorkoutSummaryCopy.notEnoughHeartRate,
          ),
          if (showRecovery && (controller.recoveryHours ?? 0) > 0)
            WorkoutStatTile(stat: _recoveryStat(controller)),
        ],
      );
    }
    final effect = controller.trainingEffect;
    final recovery = showRecovery ? controller.recoveryHours : null;
    final vo2 = controller.vo2Max;
    return WorkoutCard(
      gap: TdSize.sp8,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.load,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp8,
            children: [
              if (controller.loadLabel != null)
                TdPill(
                  label: controller.loadLabel!,
                  tone: controller.loadLabel == WorkoutSummaryCopy.aboveUsual
                      ? PillTone.accent
                      : PillTone.well,
                  size: PillSize.status,
                ),
              WorkoutInfoButton(onTap: controller.openLoadInfo),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              WorkoutSummaryCopy.loadText(load),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsNum44,
                fontWeight: TdWeight.fwBold,
                color: context.td.ink,
                letterSpacing: -1.5,
                height: 56 / TdSize.fsNum44,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            const Spacer(),
            if (usual != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp1,
                children: [
                  const WorkoutCaption(WorkoutSummaryCopy.usual),
                  Text(
                    WorkoutSummaryCopy.loadText(usual),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsH3,
                      fontWeight: TdWeight.fwBold,
                      color: context.td.mut,
                      height: 28 / TdSize.fsH3,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ],
              ),
          ],
        ),
        WorkoutLoadTrack(load: load, usual: usual),
        if (effect != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp5,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: WorkoutCaption(WorkoutSummaryCopy.trainingEffect),
                  ),
                  Text(
                    WorkoutSummaryCopy.effectText(
                      effect,
                      controller.trainingEffectLabel,
                    ),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: context.td.ink,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ],
              ),
              WorkoutEffectScale(effect: effect),
            ],
          ),
        if (recovery != null || vo2 != null)
          Row(
            spacing: TdSize.sp8,
            children: [
              if (recovery != null)
                Expanded(
                  child: WorkoutStatTile(
                    stat: WorkoutStat(
                      label: WorkoutSummaryCopy.timeToRecover,
                      value: WorkoutSummaryCopy.hoursText(recovery),
                    ),
                  ),
                ),
              if (vo2 != null)
                Expanded(
                  child: WorkoutStatTile(
                    stat: WorkoutStat(
                      label: WorkoutSummaryCopy.vo2Max,
                      value: _vo2(vo2),
                      unit: WorkoutSummaryCopy.vo2Unit,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  static String _vo2(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}

/// The time in each heart-rate zone.
class WorkoutZonesCard extends StatelessWidget {
  const WorkoutZonesCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final zones = controller.zones;
    if (zones.isEmpty) {
      return const WorkoutCard(
        gap: TdSize.sp6,
        children: [
          WorkoutCardHead(caption: WorkoutSummaryCopy.timeInZones),
          WorkoutPlaceholder(
            icon: TdIcons.heartOff,
            text: WorkoutSummaryCopy.noZones,
          ),
        ],
      );
    }
    final byZone = {for (final zone in zones) zone.zone: zone.sec};
    final highest = byZone.values.fold<int>(0, (a, b) => a > b ? a : b);
    final total = byZone.values.fold<int>(0, (a, b) => a + b);
    return WorkoutCard(
      gap: TdSize.sp5,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.timeInZones,
          trailing: WorkoutLink(
            label: WorkoutSummaryCopy.editZones,
            onTap: () => unawaited(controller.openZones()),
          ),
        ),
        for (var zone = 5; zone >= 0; zone--)
          if (zone > 0 || (byZone[zone] ?? 0) > 0) ...[
            _ZoneRow(zone: zone, seconds: byZone[zone] ?? 0, highest: highest),
            Padding(
              padding: EdgeInsets.only(
                left:
                    MediaQuery.textScalerOf(context).scale(TdSize.sp20) +
                    TdSize.sp8,
              ),
              child: Obx(
                () => WorkoutTinyCaps(
                  WorkoutSummaryCopy.zoneDetail(
                    controller.zoneRange(zone),
                    total == 0 ? 0 : (100 * (byZone[zone] ?? 0) / total).round(),
                  ),
                ),
              ),
            ),
          ],
      ],
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow({
    required this.zone,
    required this.seconds,
    required this.highest,
  });

  final int zone;
  final int seconds;
  final int highest;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final filled = highest == 0 ? 0.0 : seconds / highest;
    final scaler = MediaQuery.textScalerOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp15),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            width: scaler.scale(TdSize.sp20),
            child: WorkoutTinyCaps('Z$zone'),
          ),
          Expanded(
            child: SizedBox(
              height: TdSize.sp10,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.well,
                        borderRadius: BorderRadius.circular(TdSize.rPill),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: filled,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: zoneColor(colors, zone),
                            borderRadius: BorderRadius.circular(TdSize.rPill),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: scaler.scale(TdSize.sp40),
            child: Text(
              WorkoutSummaryCopy.zoneMinutes(seconds),
              maxLines: 1,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The comparison with the last similar workout.
class WorkoutVsCard extends StatelessWidget {
  const WorkoutVsCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final compare = controller.compareToLast;
    if (compare == null) return const SizedBox.shrink();
    final pace = _averagePace(controller.durationSec, controller.distanceM);
    final move = compare.paceDeltaSec;
    final paceDelta = move == null || move == 0 ? null : move;
    final avgDelta = controller.compareAvgHrDelta;
    final liftedDelta = controller.compareLiftedKgDelta;
    final dayKey = compare.dayKey;
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        WorkoutCardHead(
          caption: dayKey == null
              ? WorkoutSummaryCopy.vs
              : '${WorkoutSummaryCopy.vs} '
                    '${WorkoutSummaryCopy.compareDate(dayKey)}',
          value: controller.compareLabel,
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: _VsTile(
                label: WorkoutSummaryCopy.avgHr,
                value: controller.avgHr == null
                    ? WorkoutSummaryCopy.dash
                    : '${controller.avgHr}',
                delta: avgDelta == null || avgDelta == 0
                    ? null
                    : '${avgDelta.abs()}',
                faster: (avgDelta ?? 0) < 0,
              ),
            ),
            if (pace != null)
              Expanded(
                child: _VsTile(
                  label: WorkoutSummaryCopy.pace,
                  value: WorkoutSummaryCopy.paceText(paceInChosenUnit(pace)),
                  delta: paceDelta == null
                      ? null
                      : WorkoutSummaryCopy.paceDelta(
                          paceInChosenUnit(paceDelta.abs()),
                        ),
                  faster: (paceDelta ?? 0) < 0,
                ),
              )
            else if (liftedDelta != null)
              Expanded(
                child: _VsTile(
                  label: WorkoutSummaryCopy.lifted,
                  value: WorkoutSummaryCopy.liftedText(controller.liftedKg),
                  delta: liftedDelta == 0 ? null : '${liftedDelta.abs()}',
                  faster: liftedDelta < 0,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static int? _averagePace(int? durationSec, int? distanceM) {
    if (durationSec == null || distanceM == null || distanceM <= 0) {
      return null;
    }
    return (durationSec * 1000 / distanceM).round();
  }
}

class _VsTile extends StatelessWidget {
  const _VsTile({
    required this.label,
    required this.value,
    this.delta,
    this.faster = false,
  });

  final String label;
  final String value;
  final String? delta;
  final bool faster;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp9,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          WorkoutTinyCaps(label),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: TdSize.sp6,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsValue,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 24 / TdSize.fsValue,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
              ),
              if (delta != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp2,
                  children: [
                    Icon(
                      faster ? TdIcons.arrowDown : TdIcons.arrowUp,
                      size: TdSize.sp12,
                      color: colors.acx,
                    ),
                    Text(
                      delta!,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.acx,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The four key stat tiles of each sport state.
class WorkoutKeyStats extends StatelessWidget {
  const WorkoutKeyStats({super.key, required this.stats});

  final List<WorkoutStat> stats;

  @override
  Widget build(BuildContext context) {
    return WorkoutStatRow(stats: stats);
  }
}

/// The strength sets, grouped by exercise.
class _StrengthCards extends StatelessWidget {
  const _StrengthCards({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutHero(
          caption: WorkoutSummaryCopy.lifted,
          value: WorkoutSummaryCopy.liftedText(controller.liftedKg),
          unit: weightUnitLabel(),
          sideCaption: WorkoutSummaryCopy.duration,
          sideValue: controller.durationSec == null
              ? WorkoutSummaryCopy.dash
              : WorkoutSummaryCopy.durationText(controller.durationSec!),
          pills: [
            if (_intensityPill(controller, TdIcons.activity) != null)
              _intensityPill(controller, TdIcons.activity)!,
          ],
        ),
        _SetsCard(controller: controller),
        _RestCard(controller: controller),
        if (controller.hrDropBpm != null) _dropCard(controller),
        WorkoutHrCard(controller: controller),
        WorkoutLoadCard(controller: controller),
        WorkoutZonesCard(controller: controller),
        WorkoutVsCard(controller: controller),
        WorkoutKeyStats(
          stats: [
            _kcalStat(controller),
            WorkoutStat(
              label: WorkoutSummaryCopy.peak,
              value: controller.maxHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.maxHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.maxHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.statSets,
              value: '${controller.setsDone}',
              unit: WorkoutSummaryCopy.statSetsUnit,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.steps,
              value: controller.steps == null
                  ? WorkoutSummaryCopy.noValue
                  : WorkoutSummaryCopy.count(controller.steps!),
              unit: WorkoutSummaryCopy.stepsUnit,
              missing: controller.steps == null,
            ),
          ],
        ),
      ],
    );
  }
}

class _SetsCard extends StatelessWidget {
  const _SetsCard({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return WorkoutCard(
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.sets,
          value: WorkoutSummaryCopy.setsDone(
            controller.setsDone,
            controller.setsTotal,
          ),
        ),
        for (final group in controller.exerciseSets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp1,
                    children: [
                      Text(
                        group.exercise ?? WorkoutSummaryCopy.dash,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                      Text(
                        WorkoutSummaryCopy.setsText(
                          count: group.sets.length,
                          reps: group.sets.first.reps,
                          kg: group.sets.first.kg,
                        ),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: TdSize.sp6,
                  children: [
                    for (final set in group.sets)
                      if (set.done == false)
                        const SizedBox(width: TdSize.sp20, height: TdSize.sp20)
                      else
                        Container(
                          width: TdSize.sp20,
                          height: TdSize.sp20,
                          decoration: BoxDecoration(
                            color: colors.dg,
                            shape: BoxShape.circle,
                          ),
                        ),
                    if (group.sets.any((set) => set.done == false))
                      Text(
                        WorkoutSummaryCopy.skipped,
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
          ),
      ],
    );
  }
}

class _RestCard extends StatelessWidget {
  const _RestCard({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final rest = controller.avgRestSec;
    final rests = [
      for (final set in controller.sets)
        if (set.restSec != null) set.restSec!,
    ];
    final label = controller.avgRestLabel;
    if (rest == null) {
      return WorkoutCard(
        gap: TdSize.sp6,
        children: [
          WorkoutCardHead(
            caption: WorkoutSummaryCopy.restAfterSets,
            trailing: _restChip(label),
          ),
        ],
      );
    }
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.restAfterSets,
          trailing: _restChip(label),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp8,
          children: [
            Text(
              WorkoutSummaryCopy.durationText(rest),
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsNum46,
                fontWeight: TdWeight.fwBold,
                color: context.td.ink,
                letterSpacing: -2,
                height: 59 / TdSize.fsNum46,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            const Flexible(
              child: Padding(
                padding: EdgeInsets.only(bottom: TdSize.sp6),
                child: WorkoutCaption.plain(WorkoutSummaryCopy.restCaption),
              ),
            ),
          ],
        ),
        if (rests.isNotEmpty) WorkoutRestBars(rests: rests),
      ],
    );
  }

  /// The server's word for the rest move, or nothing when it sent none.
  static Widget? _restChip(String? label) => label == null
      ? null
      : TdPill(label: label, icon: TdIcons.trendingDown, size: PillSize.status);
}

/// The HIIT rounds and their recovery.
class _HiitCards extends StatelessWidget {
  const _HiitCards({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final rounds = controller.rounds;
    final hardest = controller.hardestRound?.round;
    final work = controller.workSec;
    final rest = controller.restSec;
    final drop = controller.avgRestDropBpm;
    final drops = [
      for (final round in rounds)
        if (round.restDropBpm != null) round.restDropBpm!,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutHero(
          caption: WorkoutSummaryCopy.rounds,
          value: '${rounds.length}',
          unit: WorkoutSummaryCopy.roundsUnit,
          sideCaption: WorkoutSummaryCopy.duration,
          sideValue: controller.durationSec == null
              ? WorkoutSummaryCopy.dash
              : WorkoutSummaryCopy.durationText(controller.durationSec!),
          pills: [
            if (_intensityPill(controller, TdIcons.flame) != null)
              _intensityPill(controller, TdIcons.flame)!,
            if (work != null && rest != null)
              TdPill(
                label: WorkoutSummaryCopy.workRest(work, rest),
                tone: PillTone.well,
              ),
          ],
        ),
        WorkoutCard(
          gap: TdSize.sp6,
          children: [
            const WorkoutCardHead(
              caption: WorkoutSummaryCopy.eachRound,
              value: WorkoutSummaryCopy.peakBpm,
            ),
            WorkoutRoundBars(
              rounds: [
                for (final round in rounds)
                  if (round.bpm != null) round.bpm!,
              ],
            ),
            if (hardest != null)
              Text(
                WorkoutSummaryCopy.hardestRound(hardest),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: context.td.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
          ],
        ),
        WorkoutCard(
          gap: TdSize.sp6,
          children: [
            WorkoutCardHead(
              caption: WorkoutSummaryCopy.recoveryPerRest,
              value: drop == null ? null : WorkoutSummaryCopy.averageDrop(drop),
            ),
            if (drops.isNotEmpty) WorkoutRecoveryBars(drops: drops),
          ],
        ),
        if (controller.hrDropBpm != null) _dropCard(controller),
        WorkoutHrCard(controller: controller),
        WorkoutLoadCard(controller: controller),
        WorkoutZonesCard(controller: controller),
        if (controller.weekSessions != null)
          WorkoutCard(
            gap: TdSize.sp6,
            children: [
              WorkoutCardHead(
                caption: WorkoutSummaryCopy.thisWeek,
                value: WorkoutSummaryCopy.weekSessionsText(
                  controller.weekSessions!,
                ),
              ),
            ],
          ),
        WorkoutKeyStats(
          stats: [
            _kcalStat(controller),
            WorkoutStat(
              label: WorkoutSummaryCopy.peak,
              value: controller.maxHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.maxHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.maxHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.avgHr,
              value: controller.avgHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.avgHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.avgHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.statRest,
              value: rest == null ? WorkoutSummaryCopy.dash : '$rest',
              unit: WorkoutSummaryCopy.restUnit,
              missing: rest == null,
            ),
          ],
        ),
        if (controller.steps != null)
          WorkoutKeyStats(stats: [_stepsStat(controller)]),
      ],
    );
  }
}

/// The mind session: the settled heart rate, its line and the week.
class _MindCards extends StatelessWidget {
  const _MindCards({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final start = controller.hrStart;
    final end = controller.hrEnd;
    final settled = start != null && end != null ? start - end : null;
    final week = controller.mindfulWeek;
    final done = week?.done;
    final total = week?.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutHero(
          caption: WorkoutSummaryCopy.heartSettled,
          value: settled == null
              ? WorkoutSummaryCopy.dash
              : settled == 0
              ? '0'
              : '${WorkoutSummaryCopy.minus}${settled.abs()}',
          unit: WorkoutSummaryCopy.bpm,
          sideCaption: WorkoutSummaryCopy.duration,
          sideValue: controller.durationSec == null
              ? WorkoutSummaryCopy.dash
              : WorkoutSummaryCopy.durationText(controller.durationSec!),
          pills: [
            if (start != null && end != null)
              TdPill(
                label: WorkoutSummaryCopy.heartRange(start, end),
                icon: TdIcons.heartPulse,
              ),
          ],
        ),
        WorkoutCard(
          gap: TdSize.sp6,
          children: [
            WorkoutCardHead(
              caption: WorkoutSummaryCopy.heartRate,
              trailing: controller.hrMin == null
                  ? null
                  : WorkoutHeadValue(
                      WorkoutSummaryCopy.minMax(
                        controller.hrMin!,
                        controller.maxHr,
                      ),
                    ),
            ),
            Obx(
              () => WorkoutCalmChart(
                values: [
                  for (final sample in controller.samples) sample.bpm,
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                WorkoutTinyCaps(
                  '${WorkoutSummaryCopy.start} ${start ?? WorkoutSummaryCopy.dash}',
                ),
                WorkoutTinyCaps(
                  '${WorkoutSummaryCopy.end} ${end ?? WorkoutSummaryCopy.dash}',
                ),
              ],
            ),
          ],
        ),
        if (controller.hrDropBpm != null) _dropCard(controller),
        if (controller.zones.isNotEmpty)
          WorkoutZonesCard(controller: controller),
        if (done != null && total != null && total > 0)
          WorkoutCard(
            gap: TdSize.sp6,
            children: [
              WorkoutCardHead(
                caption: WorkoutSummaryCopy.mindfulThisWeek,
                value: WorkoutSummaryCopy.mindfulPair(done, total),
              ),
              Row(
                spacing: TdSize.sp10,
                children: [
                  for (var index = 0; index < total; index++)
                    TdDot(kind: index < done ? DotKind.good : DotKind.pending),
                ],
              ),
            ],
          ),
        WorkoutKeyStats(
          stats: [
            WorkoutStat(
              label: WorkoutSummaryCopy.avgHr,
              value: controller.avgHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.avgHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.avgHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.statLowest,
              value: controller.hrMin == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.hrMin}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.hrMin == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.statBreath,
              value: controller.breathRpm == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.breathRpm!.round()}',
              unit: WorkoutSummaryCopy.breathUnit,
              missing: controller.breathRpm == null,
            ),
            _kcalStat(controller),
          ],
        ),
        if (controller.steps != null || (controller.recoveryHours ?? 0) > 0)
          WorkoutKeyStats(
            stats: [
              if ((controller.recoveryHours ?? 0) > 0) _recoveryStat(controller),
              if (controller.steps != null) _stepsStat(controller),
            ],
          ),
      ],
    );
  }
}

/// The hours in the hero and, when any are left, the clock below. [hours] null
/// draws a dash.
class WorkoutRecoveryCards extends StatelessWidget {
  const WorkoutRecoveryCards({super.key, required this.hours});

  final int? hours;

  @override
  Widget build(BuildContext context) {
    final hours = this.hours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutHero(
          caption: WorkoutSummaryCopy.timeToRecover,
          value: hours == null ? WorkoutSummaryCopy.dash : '$hours',
          unit: WorkoutSummaryCopy.hours,
          huge: true,
          pills: const [
            TdPill(label: WorkoutSummaryCopy.takeItEasy, icon: TdIcons.moon),
            TdPill(label: WorkoutSummaryCopy.hardEffort, tone: PillTone.well),
          ],
        ),
        if (hours != null && hours > 0)
          WorkoutCard(
            gap: TdSize.sp10,
            children: [
              const WorkoutCardHead(
                caption: WorkoutSummaryCopy.recoveryClock,
                value: WorkoutSummaryCopy.hoursToGo,
              ),
              WorkoutRecoveryClock(hours: hours),
            ],
          ),
      ],
    );
  }
}

/// The time to recover view: the hours in the hero and the clock below.
class _RecoveryCards extends StatelessWidget {
  const _RecoveryCards({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final hours = controller.recoveryHours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutRecoveryCards(hours: hours),
        WorkoutLoadCard(controller: controller, showRecovery: false),
        WorkoutDropCard(
          drop: controller.hrDropBpm,
          label: controller.hrDropLabel,
        ),
        WorkoutZonesCard(controller: controller),
        WorkoutKeyStats(
          stats: [
            _kcalStat(controller),
            WorkoutStat(
              label: WorkoutSummaryCopy.peak,
              value: controller.maxHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.maxHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.maxHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.avgHr,
              value: controller.avgHr == null
                  ? WorkoutSummaryCopy.dash
                  : '${controller.avgHr}',
              unit: WorkoutSummaryCopy.bpm,
              missing: controller.avgHr == null,
            ),
            WorkoutStat(
              label: WorkoutSummaryCopy.steps,
              value: controller.steps == null
                  ? WorkoutSummaryCopy.noValue
                  : WorkoutSummaryCopy.compactCount(controller.steps!),
              unit: WorkoutSummaryCopy.stepsUnit,
              missing: controller.steps == null,
            ),
          ],
        ),
      ],
    );
  }
}

/// The page under the Load info sheet: the header and the Load card.
class _LoadCards extends StatelessWidget {
  const _LoadCards({required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [WorkoutLoadCard(controller: controller)],
    );
  }
}

/// The small route picture that opens the Route map; absent without a route.
class WorkoutRouteCard extends StatelessWidget {
  const WorkoutRouteCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  static const double _mapHeight = 80;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final drawing = controller.route.value;
      final failed = controller.routeFailed.value;
      if (drawing == null && !failed) return const SizedBox.shrink();
      final colors = context.td;
      return Padding(
        padding: const EdgeInsets.only(top: TdSize.sp8),
        child: TdTap(
          onTap: controller.openRoute,
          child: WorkoutCard(
            gap: TdSize.sp10,
            children: [
              WorkoutCardHead(
                caption: drawing?.hasZones ?? false
                    ? WorkoutSummaryCopy.routeZones
                    : WorkoutSummaryCopy.route,
                trailing: WorkoutLink(
                  label: WorkoutSummaryCopy.map,
                  onTap: controller.openRoute,
                ),
              ),
              if (drawing == null)
                const WorkoutPlaceholder(
                  icon: TdIcons.mapPinOff,
                  text: WorkoutSummaryCopy.routeFailed,
                )
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                  child: SizedBox(
                    height: _mapHeight,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: RoutePainter(
                              drawing: drawing,
                              colors: colors,
                              inset: const EdgeInsets.all(TdSize.sp10),
                              showMarks: false,
                            ),
                          ),
                        ),
                        Positioned(
                          left: TdSize.sp8,
                          bottom: TdSize.sp8,
                          child: TdPill(
                            label: WorkoutSummaryCopy.phoneGps,
                            icon: TdIcons.smartphone,
                            tone: PillTone.well,
                            fillColor: colors.card,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
