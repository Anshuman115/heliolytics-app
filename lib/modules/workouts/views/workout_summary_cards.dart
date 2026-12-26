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
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';
import 'package:heliolytics/modules/workouts/views/workout_hr_line.dart';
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

Widget _dropCard(WorkoutSummaryController controller) => Obx(
  () => WorkoutDropCard(
    drop: controller.hrDropBpm,
    end: controller.endedAt,
    trace: controller.dropTrace.toList(),
  ),
);

/// Everything under the page's top bar: the banner, the activity header and
/// the cards OpenPencil draws for the state.
class WorkoutSummaryContent extends StatelessWidget {
  const WorkoutSummaryContent({
    super.key,
    required this.controller,
    required this.state,
    required this.showDrop,
    this.note,
  });

  final WorkoutSummaryController controller;
  final WorkoutSummaryState state;

  /// Draws the heart rate drop card.
  final bool showDrop;

  /// The server's handwritten line for this workout.
  final String? note;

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
          ),
          _RunCards(controller: controller, showDrop: showDrop),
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
          _RunCards(controller: controller, showDrop: showDrop),
        ] else ...[
          WorkoutSummaryHeader(
            title: controller.sportName,
            span: _span(controller),
            sportType: controller.sportType,
            sportId: controller.sportId,
          ),
          switch (state) {
            WorkoutSummaryState.run => _RunCards(
              controller: controller,
              showDrop: showDrop,
            ),
            WorkoutSummaryState.mind => _MindCards(controller: controller),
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
  const _RunCards({
    required this.controller,
    this.serverCards = true,
    this.showDrop = false,
  });

  final WorkoutSummaryController controller;
  final bool showDrop;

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
        if (showDrop) _dropCard(controller),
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
          ],
        ),
      ],
    );
  }
}

/// The heart rate drop: the number and the readings around the end.
class WorkoutDropCard extends StatelessWidget {
  const WorkoutDropCard({
    super.key,
    required this.drop,
    required this.end,
    required this.trace,
  });

  /// Beats per minute the heart rate fell; null asks for a strap sync.
  final int? drop;
  final DateTime? end;

  /// The readings around [end]; empty leaves the line out.
  final List<HrPoint> trace;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final drop = this.drop;
    final end = this.end;
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        const WorkoutCardHead(caption: WorkoutSummaryCopy.heartRateDrop),
        if (drop == null)
          const WorkoutPlaceholder(
            icon: TdIcons.refreshCw,
            text: WorkoutSummaryCopy.syncForDrop,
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
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: TdSize.sp6),
                  child: WorkoutCaption.plain(
                    WorkoutSummaryCopy.bpmInOneMinute,
                  ),
                ),
              ),
            ],
          ),
          if (trace.isNotEmpty && end != null) ...[
            WorkoutDropChart(
              trace: trace,
              end: end,
              reach: WorkoutSummaryController.dropReach,
            ),
            const Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: TdSize.sp8,
              children: [
                WorkoutTinyCaps(WorkoutSummaryCopy.minuteBefore),
                WorkoutTinyCaps(WorkoutSummaryCopy.end),
                WorkoutTinyCaps(WorkoutSummaryCopy.minuteAfter),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// The per-kilometre splits.
class WorkoutSplitsCard extends StatelessWidget {
  const WorkoutSplitsCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final splits = [...?controller.splits];
    if (splits.isEmpty) return const SizedBox.shrink();
    splits.sort((a, b) => a.km.compareTo(b.km));
    final fastest = _fastest(splits);
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.splits,
          trailing: fastest == null
              ? null
              : WorkoutHeadValue(
                  WorkoutSummaryCopy.fastestSplit([
                    for (final split in splits)
                      if (split.sec == fastest) split.km,
                  ], fastest),
                  strong: true,
                ),
        ),
        WorkoutSplitBars(splits: splits, fastestSec: fastest),
        if (fastest != null)
          const WorkoutTinyCaps(WorkoutSummaryCopy.tallerIsFaster),
      ],
    );
  }

  /// The best pace of [splits]; null when there is none to compare it with.
  static int? _fastest(List<ActivitySplit> splits) {
    var fastest = splits.first.sec;
    var slowest = fastest;
    for (final split in splits) {
      if (split.sec < fastest) fastest = split.sec;
      if (split.sec > slowest) slowest = split.sec;
    }
    return fastest == slowest ? null : fastest;
  }
}

/// The load, its usual mark, the training effect and the recovery tiles.
class WorkoutLoadCard extends StatelessWidget {
  const WorkoutLoadCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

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
          if ((controller.recoveryHours ?? 0) > 0)
            WorkoutStatTile(stat: _recoveryStat(controller)),
        ],
      );
    }
    final effect = controller.trainingEffect;
    final recovery = controller.recoveryHours;
    return WorkoutCard(
      gap: TdSize.sp8,
      children: [
        WorkoutCardHead(
          caption: WorkoutSummaryCopy.load,
          trailing: WorkoutInfoButton(onTap: controller.openLoadInfo),
        ),
        WorkoutEndsRow(
          start: Text(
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
          end: usual == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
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
                    WorkoutSummaryCopy.effectText(effect),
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
        if (recovery != null) WorkoutStatTile(stat: _recoveryStat(controller)),
      ],
    );
  }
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
          if (zone > 0 || (byZone[zone] ?? 0) > 0)
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp5,
                children: [
                  _ZoneRow(
                    zone: zone,
                    seconds: byZone[zone] ?? 0,
                    highest: highest,
                  ),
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
                          total == 0
                              ? 0
                              : (100 * (byZone[zone] ?? 0) / total).round(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
    final paceDelta = switch (compare.paceDeltaSec) {
      final int sec => paceInChosenUnit(sec.abs()) * sec.sign,
      null => null,
    };
    final avgDelta = controller.compareAvgHrDelta;
    final dayKey = compare.dayKey;
    final avgHr = _VsTile(
      label: WorkoutSummaryCopy.avgHr,
      value: controller.avgHr == null
          ? WorkoutSummaryCopy.dash
          : '${controller.avgHr}',
      delta: avgDelta,
      deltaText: WorkoutSummaryCopy.heartRateDelta,
    );
    final paceTile = pace == null
        ? null
        : _VsTile(
            label: WorkoutSummaryCopy.pace,
            value: WorkoutSummaryCopy.paceText(paceInChosenUnit(pace)),
            delta: paceDelta,
            deltaText: WorkoutSummaryCopy.paceDelta,
          );
    return WorkoutCard(
      gap: TdSize.sp6,
      children: [
        WorkoutCardHead(
          caption: dayKey == null
              ? WorkoutSummaryCopy.vs
              : '${WorkoutSummaryCopy.vs} '
                    '${WorkoutSummaryCopy.compareDate(dayKey)}',
        ),
        if (tdLargeText(context)) ...[
          avgHr,
          ?paceTile,
        ] else
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(child: avgHr),
              if (paceTile != null) Expanded(child: paceTile),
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
    required this.delta,
    required this.deltaText,
  });

  final String label;
  final String value;

  /// This workout's value less the compared one's; null when unknown.
  final int? delta;
  final String Function(int delta) deltaText;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final delta = this.delta;
    return MergeSemantics(
      child: Container(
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
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 24 / TdSize.fsValue,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            if (delta != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp2,
                children: [
                  if (delta != 0)
                    Icon(
                      delta < 0 ? TdIcons.arrowDown : TdIcons.arrowUp,
                      size: TdSize.sp12,
                      color: colors.acx,
                    ),
                  Flexible(
                    child: Text(
                      deltaText(delta),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwMedium,
                        color: delta == 0 ? colors.mut : colors.acx,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// The key stat tiles of each sport state.
class WorkoutKeyStats extends StatelessWidget {
  const WorkoutKeyStats({super.key, required this.stats});

  final List<WorkoutStat> stats;

  @override
  Widget build(BuildContext context) {
    return WorkoutStatRow(stats: stats);
  }
}

/// The mind session: how the heart rate changed, and its line.
class _MindCards extends StatelessWidget {
  const _MindCards({required this.controller});

  final WorkoutSummaryController controller;

  /// The readings and the recovery hours arrive after the workout.
  @override
  Widget build(BuildContext context) => Obx(_cards);

  /// Why there is no change to show; null while the readings load.
  String? get _missing => controller.samplesLoading.value
      ? null
      : controller.mindSeriesFailed
      ? WorkoutSummaryCopy.heartRateFailed
      : WorkoutSummaryCopy.notEnoughHeartRate;

  Widget _cards() {
    final fall = controller.hrFall;
    final start = controller.hrStart;
    final end = controller.hrEnd;
    final line = workoutHrLine(controller);
    final missing = fall == null ? _missing : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        WorkoutHero(
          caption: WorkoutSummaryCopy.heartRateChange,
          value: fall == null
              ? WorkoutSummaryCopy.noValue
              : WorkoutSummaryCopy.dropValue(fall),
          unit: fall == null ? null : WorkoutSummaryCopy.bpm,
          sideCaption: WorkoutSummaryCopy.duration,
          sideValue: controller.durationSec == null
              ? WorkoutSummaryCopy.dash
              : WorkoutSummaryCopy.durationText(controller.durationSec!),
          pills: [
            if (fall != null)
              TdPill(
                label: WorkoutSummaryCopy.heartRange(start!, end!),
                icon: TdIcons.heartPulse,
                tone: PillTone.well,
              )
            else if (missing != null)
              TdPill(
                label: missing,
                icon: TdIcons.heartOff,
                tone: PillTone.well,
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
            line ?? const SizedBox(height: WorkoutHrLine.height),
            if (fall != null)
              WorkoutEndsRow(
                start: WorkoutTinyCaps(
                  WorkoutSummaryCopy.chartLabel(
                    WorkoutSummaryCopy.start,
                    start!,
                  ),
                ),
                end: WorkoutTinyCaps(
                  WorkoutSummaryCopy.chartLabel(WorkoutSummaryCopy.end, end!),
                ),
              ),
          ],
        ),
        if (controller.showsHrDrop) _dropCard(controller),
        if (controller.zones.isNotEmpty)
          WorkoutZonesCard(controller: controller),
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
