// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Evening hero: the countdown to the wind down, or the wind down itself
/// with the way to lights out.
class TodayWindDownCard extends StatelessWidget {
  const TodayWindDownCard({
    super.key,
    required this.controller,
    required this.phase,
  });

  final TodayController controller;
  final TodayEveningPhase phase;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final soon = phase == TodayEveningPhase.windDownSoon;
    final minutes = controller.minutesToWindDown;
    final headTime = soon ? controller.windDownTime : controller.bedtime;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp7,
      children: [
        TodayHead(
          minHeight: TdSize.sp22,
          children: [
            const TodayCaption(TodayCopy.windDown),
            Text(
              headTime ?? TodayCopy.dash,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwMedium,
                color: td.mut,
              ),
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TdSize.sp64 + TdSize.sp20,
          ),
          child: MergeSemantics(
            child: soon ? _countdown(context, minutes) : _now(context),
          ),
        ),
        _TodayProgressBar(progress: controller.windDownProgress),
        TodayHead(
          minHeight: TdSize.sp24 + TdSize.sp6,
          children: [
            Text(
              soon
                  ? TodayCopy.lightsOut(controller.bedtime ?? TodayCopy.dash)
                  : TodayCopy.lightsOutNow,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
            if (soon)
              const TdHandNote(
                TodayCopy.windDownNote,
                size: TdHandNoteSize.compact,
              ),
          ],
        ),
      ],
    );
  }

  Widget _countdown(BuildContext context, int? minutes) {
    final td = context.td;
    return _ends(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${minutes ?? 0}',
            style: todaySans(
              size: TdSize.fsNum84,
              weight: TdWeight.fwBold,
              color: td.ink,
              height: 1,
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp1,
          children: [
            Text(
              TodayCopy.minuteShort,
              style: todaySans(
                size: TdSize.fsTitleSm,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
            Text(
              TodayCopy.toWindDown,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ],
        ),
      ],
    );
  }

  /// Two parts at the ends of one bottom line; the second goes under the first
  /// when enlarged text leaves no room.
  Widget _ends({required List<Widget> children}) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    runAlignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.end,
    spacing: TdSize.sp8,
    runSpacing: TdSize.sp4,
    children: children,
  );

  Widget _now(BuildContext context) {
    final td = context.td;
    return _ends(
      children: [
        Text(
          TodayCopy.windDownValue,
          style: todaySans(
            size: TdSize.fsNum38,
            weight: TdWeight.fwBold,
            color: td.ink,
            height: 1,
          ),
        ),
        const TdPill(
          label: TodayCopy.now,
          tone: PillTone.accent,
          size: PillSize.status,
        ),
      ],
    );
  }
}

/// The one bar under the hero: the elapsed share of wind down to lights out,
/// then the rest of the plan.
class _TodayProgressBar extends StatelessWidget {
  const _TodayProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final elapsed = (progress * 1000).round().clamp(0, 1000);
    Widget bar(Color color) => Container(
      height: TdSize.sp6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(TdSize.rBarLg),
      ),
    );
    return SizedBox(
      height: TdSize.sp6,
      child: Row(
        children: [
          if (elapsed > 0) Expanded(flex: elapsed, child: bar(td.ac)),
          if (elapsed < 1000)
            Expanded(flex: 1000 - elapsed, child: bar(td.well)),
        ],
      ),
    );
  }
}

/// The day's stress as half-hour bars, with the mean during sleep.
class TodayEveningStressCard extends StatelessWidget {
  const TodayEveningStressCard({super.key, required this.controller});

  final TodayController controller;

  static const double _slot = TdSize.sp32 + TdSize.sp2;
  static const double _barMax = _slot - TodayStressBarMark.dotRoom;

  /// The half hours the strip draws: 07:00 to 21:30.
  static const int _firstHalfHour = 14;
  static const int _halfHours = 30;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final summary = controller.stressDay.value;
    final bars = _bars(summary?.halfHours ?? const []);
    final latestAt = summary?.latestAt;
    final latestWall = latestAt == null ? null : istWallClock(latestAt);
    final latest = latestWall == null
        ? null
        : latestWall.hour * 2 + latestWall.minute ~/ 30 - _firstHalfHour;
    final peak = bars.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );
    final duringSleep = controller.stressDay.value?.duringSleep.average;
    final sleepZone = duringSleep == null ? null : stressZoneOf(duringSleep);
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: TdSize.sp15,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.activity, size: TdSize.sp14, color: td.acx),
                const TodayCaption(TodayCopy.stressToday),
              ],
            ),
            Text(
              TodayCopy.zoneReading(
                controller.stressZone,
                controller.stressAvg,
              ),
              style: todaySans(
                size: TdSize.fsSm,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
        SizedBox(
          height: _slot,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              for (final (index, value) in bars.indexed)
                Expanded(
                  child: TodayStressBarMark(
                    height: peak <= 0 ? 0 : value / peak * _barMax,
                    zone: stressZoneOf(value),
                    latest: index == latest && value > 0,
                  ),
                ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TdSize.sp11),
          child: Row(
            children: [
              for (final label in const ['07', '12', '17', '21'])
                Expanded(
                  child: Text(
                    label,
                    style: todaySans(size: TdSize.fsTiny, color: td.dim),
                  ),
                ),
            ],
          ),
        ),
        TodayHead(
          minHeight: TdSize.sp13,
          children: [
            Text(
              TodayCopy.duringSleep,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
            Text(
              TodayCopy.sleepStress(duringSleep, sleepZone),
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.acx,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The 30 half hours from 07:00 to 21:30, empty halves drawn flat.
  static List<double> _bars(List<StressHourPoint> halfHours) {
    if (halfHours.isEmpty) return List<double>.filled(_halfHours, 0);
    return [
      for (
        var index = _firstHalfHour;
        index < _firstHalfHour + _halfHours;
        index++
      )
        halfHours.length > index ? halfHours[index].value ?? 0 : 0,
    ];
  }
}

/// The day so far: load, steps and calories, then the activities.
class TodayEveningDayCard extends StatelessWidget {
  const TodayEveningDayCard({
    super.key,
    required this.controller,
    this.onAdd,
    this.onActivityTap,
  });

  final TodayController controller;

  /// The shell's way into the activity tab from the empty day card.
  final VoidCallback? onAdd;

  /// Opens the activity page on the tapped row's activity.
  final void Function(ActivityMetric activity)? onActivityTap;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final steps = controller.steps;
    final kcal = controller.dayCaloriesKcal;
    final load = controller.trainingLoad;
    SignalTone tone(num? value) =>
        value == null ? SignalTone.missing : SignalTone.normal;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: TdSize.sp13,
          children: [
            const TodayCaption(TodayCopy.todayCaption),
            Text(
              TodayCopy.activities(controller.activities.length),
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ],
        ),
        TodaySignalTiles(
          tiles: [
            (
              label: TodayCopy.loadTile,
              value: TodayCopy.loadValue(load),
              tone: tone(load),
            ),
            (
              label: TodayCopy.stepsTile,
              value: steps == null ? null : formatStepCount(steps),
              tone: tone(steps),
            ),
            (
              label: TodayCopy.kcalTile,
              value: kcal == null ? null : formatStepCount(kcal),
              tone: tone(kcal),
            ),
          ],
        ),
        if (controller.activities.isEmpty)
          TodayEmptyActivities(
            autoDetect: controller.autoDetect,
            onAdd: onAdd,
          )
        else
          for (final activity in controller.activities)
            TodayActivityRow(
              activity: activity,
              onTap: onActivityTap == null
                  ? null
                  : () => onActivityTap!(activity),
            ),
      ],
    );
  }
}

/// Last night's score, length, stage strip and stage times.
class TodayLastNightCard extends StatelessWidget {
  const TodayLastNightCard({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final session = controller.mainSleep;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: TdSize.sp18 + TdSize.sp1,
          children: [
            const TodayCaption(TodayCopy.lastNight),
            TdPill(
              label: '${controller.sleepScore ?? TodayCopy.dash}',
              tone: PillTone.well,
              size: PillSize.status,
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TdSize.sp26),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: TdSize.sp6,
            children: [
              Text(
                TodayCopy.sleepDuration(session?.totalMins),
                style: todaySans(
                  size: TdSize.fsH2,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              Text(
                TodayCopy.efficient(controller.sleepEfficiency),
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
            ],
          ),
        ),
        if (session != null) TodayStageStrip(session: session),
        TodayHead(
          minHeight: TdSize.sp10,
          children: [
            for (final (label, mins) in _legend(session))
              Text(
                '$label ${TodayCopy.sleepDuration(mins)}',
                style: todaySans(size: TdSize.fsMicro, color: td.mut),
              ),
          ],
        ),
      ],
    );
  }

  static List<(String, int?)> _legend(SleepSession? session) => [
    (TodayCopy.light, session?.lightMins),
    (TodayCopy.rem, session?.remMins),
    (TodayCopy.deep, session?.deepMins),
    (TodayCopy.awake, session?.wakeMins),
  ];
}

/// The coming night's sleep debt, its stage strip and the reminder switch.
class TodaySleepDebtCard extends StatelessWidget {
  const TodaySleepDebtCard({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final session = controller.mainSleep;
    final debt = controller.sleepDebtMin;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp5,
      children: [
        TodayHead(
          minHeight: TdSize.sp18 + TdSize.sp1,
          children: [
            TodayCaption(TodayCopy.sleepDebt, color: td.acx),
            TdPill(
              label: controller.reminderOn
                  ? TodayCopy.switchOn
                  : TodayCopy.switchOff,
              tone: PillTone.accent,
              size: PillSize.status,
              onTap: () => Get.toNamed<void>(Routes.windDown),
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TdSize.sp24 + TdSize.sp6,
          ),
          child: MergeSemantics(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: TdSize.sp6,
              children: [
                Text(
                  TodayCopy.sleepDuration(debt),
                  style: todaySans(
                    size: TdSize.fsNum30,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  TodayCopy.behind,
                  style: todaySans(size: TdSize.fsCaption, color: td.mut),
                ),
              ],
            ),
          ),
        ),
        Text(
          TodayCopy.sleepLine(
            TodayCopy.sleepDuration(session?.totalMins),
            controller.wakeCount,
          ),
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
        if (session != null) TodayStageStrip(session: session, small: true),
        TodayHead(
          minHeight: TdSize.sp26,
          children: [
            Text(
              session == null
                  ? TodayCopy.dash
                  : '${formatChartTime(session.startedAt)}'
                        '${TodayCopy.range}'
                        '${formatChartTime(session.endedAt)}',
              style: todaySans(size: TdSize.fsTiny, color: td.mut),
            ),
            if ((debt ?? 0) >= 60)
              const TdHandNote(
                TodayCopy.catchUpNote,
                size: TdHandNoteSize.title,
              ),
          ],
        ),
      ],
    );
  }
}

/// The Evening page while the day loads: the EVENING caption, the line that
/// says the evening is being prepared, the empty day grid and the plan entry.
class TodayEveningSkeleton extends StatelessWidget {
  const TodayEveningSkeleton({super.key, this.onPlan});

  /// Opens the sleep plan from the plan entry.
  final VoidCallback? onPlan;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdLoading(
      child: TodayCard(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp18,
          horizontal: TdSize.sp20,
        ),
        gap: TdSize.sp10,
        stretch: false,
        children: [
          const TodayCaption(
            TodayCopy.eveningCaption,
            size: TdSize.fsCaption,
            height: 14 / TdSize.fsCaption,
          ),
          Text(TodayCopy.gettingTonightReady, style: _eveningBig(td.ink)),
          const TodayEmptyDots(),
          TdPill(label: TodayCopy.plan, tone: PillTone.well, onTap: onPlan),
        ],
      ),
    );
  }
}

/// The Evening page with nothing to draw: the failed, no-day-data and offline
/// frames share the caption and their big line, then the body line and plan
/// entry each frame adds.
class TodayEveningEmpty extends StatelessWidget {
  const TodayEveningEmpty({
    super.key,
    required this.title,
    this.line,
    this.plan = false,
    this.onPlan,
    this.planAccent = false,
    this.onSync,
  });

  final String title;

  /// The body line under the big line; null when the frame has none.
  final String? line;

  /// Draws the Plan entry inside the card.
  final bool plan;

  /// Opens the sleep plan from the plan entry.
  final VoidCallback? onPlan;

  /// Fills the Plan entry with the accent, as the no-day-data frame draws
  /// it; the loading skeleton uses the quiet fill.
  final bool planAccent;

  /// Draws Sync now under the line, as the morning's empty day offers it.
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      gap: TdSize.sp10,
      stretch: false,
      children: [
        const TodayCaption(
          TodayCopy.eveningCaption,
          size: TdSize.fsCaption,
          height: 14 / TdSize.fsCaption,
        ),
        Text(title, style: _eveningBig(td.ink)),
        if (line != null)
          Text(
            line!,
            style: todaySans(
              size: TdSize.fsBody,
              color: td.mut,
              height: 18 / TdSize.fsBody,
            ),
          ),
        if (plan)
          TdPill(
            label: TodayCopy.plan,
            tone: planAccent ? PillTone.accent : PillTone.well,
            onTap: onPlan,
          ),
        if (onSync != null)
          TdPill(
            label: TodayCopy.syncNow,
            icon: TdIcons.refreshCw,
            tone: PillTone.well,
            onTap: onSync,
          ),
      ],
    );
  }
}

/// OpenPencil's 34 px bold line with its 43 px line box.
TextStyle _eveningBig(Color color) => todaySans(
  size: TdSize.fsNum34,
  weight: TdWeight.fwBold,
  color: color,
  letterSpacing: -1,
  height: 43 / TdSize.fsNum34,
);
