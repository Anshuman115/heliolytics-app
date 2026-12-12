// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_body_card.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_moment_cards.dart';
import 'package:heliolytics/app/modules/today/views/today_moments_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/today_strap_alert.dart';
import 'package:heliolytics/app/modules/today/views/your_week_card.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Today page as the Moments frames draw it: the hero for the moment the
/// clock is in, then the cards that moment shows.
///
/// `today/moments` and `today/check-in` share the page; the check-in card is
/// passed in so each frame can draw the state it names.
class TodayMomentsView extends StatelessWidget {
  const TodayMomentsView({
    super.key,
    this.tag,
    this.checkIn,
    this.forceMoment,
    this.strapAlert,
  });

  final String? tag;

  TodayController get controller => Get.find<TodayController>(tag: tag);

  /// The card the page draws; null finds the registered one.
  final CheckInController? checkIn;

  /// Draws this moment whatever the clock says; the Pen frames use it.
  final TodayMoment? forceMoment;

  /// The strap alert row's controller; null finds a registered one and draws
  /// no row when none is registered.
  final StrapAlertController? strapAlert;

  CheckInController get _checkIn =>
      checkIn ?? Get.find<CheckInController>();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final alert =
        strapAlert ??
        (Get.isRegistered<StrapAlertController>()
            ? Get.find<StrapAlertController>()
            : null);
    return Obx(() {
      final moment = forceMoment ?? controller.moment;
      return Container(
        decoration: BoxDecoration(
          color: td.bg,
          borderRadius: BorderRadius.circular(TdSize.rScreen),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp16,
                TdSize.sp18,
                TdSize.sp16,
                TdSize.sp16,
              ),
              child: Column(
                spacing: TdSize.sp10,
                children: [
                  _TopBar(controller: controller),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        spacing: TdSize.sp8,
                        children: _body(moment, alert),
                      ),
                    ),
                  ),
                  TdNav(
                    active: NavTab.today,
                    onTap: (tab) => Get.find<ShellNavController>().open(tab),
                  ),
                ],
              ),
            ),
            if (alert != null)
              Positioned.fill(
                child: StrapAlertSheetLayer(controller: alert),
              ),
          ],
        ),
      );
    });
  }

  List<Widget> _body(TodayMoment moment, StrapAlertController? alert) =>
      switch (moment) {
    TodayMoment.waking => [
      _WakingHero(controller: controller),
      MomentsCheckInCard(controller: _checkIn),
      TodayBodyCard(
        controller: controller,
        caption: TodayMomentsCopy.bodyThisMorning,
        height: TdSize.sp64 + TdSize.sp15,
      ),
      MomentsLastNightCard(
        session: controller.mainSleep,
        score: controller.sleepScore,
        height: TdSize.sp64 + TdSize.sp16 + TdSize.sp5,
      ),
      _Pair(
        left: _HeartRate(contextRead: controller),
        right: MomentsStepsPairCard(
          total: controller.steps,
          goal: controller.stepsGoal,
          hourly: controller.stepsDay.value?.hourly ?? const [],
          goalMet: controller.stepGoalMet,
          asOf: controller.clock.value,
        ),
      ),
    ],
    TodayMoment.midday => [
      _MiddayHero(controller: controller),
      if (alert != null) StrapAlertCard(controller: alert),
      _Pair(
        left: MomentsRecoveryCard(
          score: controller.readiness,
          verdict: controller.verdict?.label,
          dots: _recoveryDots(controller),
        ),
        right: MomentsLastNightCard(
          session: controller.mainSleep,
          score: controller.sleepScore,
        ),
      ),
      MomentsStepsCard(
        total: controller.steps,
        goal: controller.stepsGoal,
        hourly: controller.stepsDay.value?.hourly ?? const [],
        caption: controller.stepsAheadOfUsual
            ? TodayMomentsCopy.aheadOfUsual
            : null,
        goalMet: controller.stepGoalMet,
        asOf: controller.clock.value,
      ),
      TodayBodyCard(
        controller: controller,
        caption: TodayMomentsCopy.bodyToday,
        height: TdSize.sp64 + TdSize.sp15,
      ),
    ],
    TodayMoment.workout => [
      _WorkoutHero(controller: controller),
      MomentsEnergyCard(
        value: controller.energyNow,
        usedSinceWaking: controller.energyDrained,
      ),
      _Pair(
        left: MomentsLoadCard(
          bars: controller.loadBars,
          value: controller.trainingLoad,
        ),
        right: MomentsToRecoverCard(
          readyAt: controller.recoveryTime.value?.readyAt,
          recovered: controller.recoveryTime.value?.recovered ?? false,
          hoursLeft: controller.recoveryTime.value?.hoursLeft,
        ),
      ),
      MomentsStepsCard(
        total: controller.steps,
        goal: controller.stepsGoal,
        hourly: controller.stepsDay.value?.hourly ?? const [],
        caption: _addsAbout(controller),
        goalMet: controller.stepGoalMet,
        asOf: controller.clock.value,
      ),
      MomentsLastNightRow(
        session: controller.mainSleep,
        score: controller.sleepScore,
      ),
    ],
    TodayMoment.during => [
      _DuringHero(controller: controller),
      MomentsStepsCard(
        total: controller.steps,
        goal: controller.stepsGoal,
        hourly: controller.stepsDay.value?.hourly ?? const [],
        caption: _liveAdds(controller),
        goalMet: controller.stepGoalMet,
        asOf: controller.clock.value,
      ),
      _Pair(
        left: MomentsRecoveryCard(
          score: controller.readiness,
          verdict: controller.verdict?.label,
          dots: _recoveryDots(controller),
        ),
        right: MomentsLastNightCard(
          session: controller.mainSleep,
          score: controller.sleepScore,
        ),
      ),
    ],
    TodayMoment.after => [
      _AfterHero(controller: controller),
      _Pair(
        left: MomentsLoadCard(
          bars: controller.loadBars,
          value: controller.trainingLoad,
        ),
        right: MomentsToRecoverCard(
          readyAt: controller.recoveryTime.value?.readyAt,
          recovered: controller.recoveryTime.value?.recovered ?? false,
          hoursLeft: controller.recoveryTime.value?.hoursLeft,
        ),
      ),
      MomentsEnergyCard(
        value: controller.energyNow,
        usedByWorkout: controller.energyRunDrain,
      ),
      _Pair(
        left: MomentsStepsPairCard(
          total: controller.steps,
          goal: controller.stepsGoal,
          hourly: controller.stepsDay.value?.hourly ?? const [],
          goalMet: controller.stepGoalMet,
          asOf: controller.clock.value,
        ),
        right: MomentsLastNightCard(
          session: controller.mainSleep,
          score: controller.sleepScore,
        ),
      ),
    ],
    TodayMoment.evening => [
      _EveningHero(controller: controller),
      MomentsEnergyCard(
        value: controller.energyNow,
        usedSinceWaking: controller.energyDrained,
      ),
      _Pair(
        left: MomentsLoadCard(
          bars: controller.loadBars,
          value: controller.trainingLoad,
        ),
        right: _HeartRate(contextRead: controller),
      ),
      MomentsLastNightRow(
        session: controller.mainSleep,
        score: controller.sleepScore,
      ),
      YourWeekCard(
        week: controller.weekSummary.value,
        dayKey: controller.selectedDayKey.value,
        stepGoal: controller.stepsGoal,
        onOpen: () => Get.toNamed<void>(
          Routes.yourWeekFor(controller.selectedDayKey.value),
        ),
      ),
    ],
    TodayMoment.night => [
      _NightHero(controller: controller),
      _Pair(
        left: _NightEnergy(controller: controller),
        right: _HeartRate(contextRead: controller),
      ),
      MomentsStepsCard(
        total: controller.steps,
        goal: controller.stepsGoal,
        hourly: controller.stepsDay.value?.hourly ?? const [],
        caption: controller.stepsAheadOfUsual
            ? TodayMomentsCopy.aheadOfUsual
            : null,
        goalMet: controller.stepGoalMet,
        asOf: controller.clock.value,
        height: TdSize.sp64 + TdSize.sp32 + TdSize.sp3,
      ),
      MomentsLastNightRow(
        session: controller.mainSleep,
        score: controller.sleepScore,
      ),
    ],
  };

  static String? _addsAbout(TodayController controller) {
    final projection = controller.workoutProjectionSteps;
    final usual = controller.usualWorkout;
    if (projection == null || usual == null) return null;
    return TodayMomentsCopy.addsAbout(usual.name, projection);
  }

  static String? _liveAdds(TodayController controller) {
    final live = controller.liveWorkout;
    final steps = live?.steps;
    if (live == null || steps == null) return null;
    return TodayMomentsCopy.adds(live.sportName, steps);
  }

  static List<bool> _recoveryDots(TodayController controller) {
    final dots = controller.dots;
    final tail = dots.length <= 7 ? dots : dots.sublist(dots.length - 7);
    return [
      for (var index = 0; index < 7; index++)
        index < tail.length && tail[index] == ReadinessBand.good,
    ];
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Obx(() {
      final offline = controller.offline;
      return TdTopBar(
        kind: TopBarKind.today,
        title: controller.title,
        status: offline
            ? TodayCopy.offline
            : TodayCopy.percent(controller.batteryPercent.value),
        statusColor: offline ? td.acx : null,
      );
    });
  }
}

class _Pair extends StatelessWidget {
  const _Pair({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    );
  }
}

/// The HEART RATE partner card, fed from the day's heart rate summary.
class _HeartRate extends StatelessWidget {
  const _HeartRate({required this.contextRead});

  final TodayController contextRead;

  @override
  Widget build(BuildContext context) {
    final summary = contextRead.heartRateDay.value;
    return MomentsHeartRateCard(
      value: summary?.value?.round(),
      resting: contextRead.day.value?.restingHr?.round(),
      samples: summary?.chart.map((point) => point.value).toList() ?? const [],
    );
  }
}

/// The NIGHT energy partner card: the level left and the line that says sleep
/// refills it.
class _NightEnergy extends StatelessWidget {
  const _NightEnergy({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const TodayCaption(TodayMomentsCopy.energy),
            Icon(TdIcons.batteryLow, size: TdSize.sp14, color: td.acx),
          ],
        ),
        Row(
          spacing: TdSize.sp4,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              controller.energyNow == null ? TodayCopy.dash : '${controller.energyNow}',
              style: todaySans(
                size: TdSize.fsH3,
                weight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -0.6,
                height: 1,
              ),
            ),
            Text(
              TodayMomentsCopy.left,
              style: todaySans(size: TdSize.fsTiny, color: td.mut),
            ),
          ],
        ),
        MomentsEnergyBar(value: controller.energyNow),
        Text(
          TodayMomentsCopy.sleepRefillsIt,
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

/// A 22 px hero row: the big number on the left, the trailing block on the
/// right.
class _HeroValue extends StatelessWidget {
  const _HeroValue({required this.left, this.right});

  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: TdSize.sp64,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [left, if (right != null) right!],
      ),
    );
  }
}

Widget _heroNumber(String text, {double size = TdSize.fsDisplaySm}) {
  return Builder(
    builder: (context) => Text(
      text,
      style: todaySans(
        size: size,
        weight: TdWeight.fwBold,
        color: context.td.ink,
        letterSpacing: -2.4,
        height: 0.9,
      ),
    ),
  );
}

class _HeroHead extends StatelessWidget {
  const _HeroHead({required this.caption, required this.right, this.live = false});

  final String caption;
  final String right;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp22,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            spacing: TdSize.sp6,
            children: [
              if (live)
                Container(
                  width: TdSize.sp8,
                  height: TdSize.sp8,
                  decoration: BoxDecoration(
                    color: td.ac,
                    shape: BoxShape.circle,
                  ),
                ),
              TodayCaption(caption),
            ],
          ),
          Text(
            right,
            style: todaySans(
              size: TdSize.fsXs,
              weight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFoot extends StatelessWidget {
  const _HeroFoot({required this.small, this.note});

  final String small;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: (TdSize.sp20 + TdSize.sp10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(small, style: todaySans(size: TdSize.fsXs, color: td.mut)),
          if (note != null)
            Text(
              note!,
              style: TextStyle(
                fontFamily: TdFont.fontHand,
                fontSize: TdSize.fsValueLg,
                fontWeight: TdWeight.fwSemibold,
                color: td.acx,
                height: 1,
              ),
            ),
        ],
      ),
    );
  }
}

class _WakingHero extends StatelessWidget {
  const _WakingHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp40 + TdSize.sp2,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.wakingCaption,
          right: TodayMomentsCopy.clock(controller.clock.value),
        ),
        _HeroValue(
          left: _heroNumber(
            controller.readiness == null ? TodayCopy.dash : '${controller.readiness}',
          ),
          right: controller.verdict == null
              ? null
              : TdVerdict(
                  icon: _verdictIcon(controller.verdict!),
                  label: controller.verdict!.label,
                ),
        ),
        SizedBox(
          height: TdSize.sp64 + TdSize.sp12,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var row = 0; row < 3; row++)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (var column = 0; column < 10; column++)
                      if (row * 10 + column < controller.dots.length)
                        TdDot(
                          kind: _dotKind(
                            controller.dots[row * 10 + column],
                          ),
                        ),
                  ],
                ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Row(
                spacing: TdSize.sp12,
                children: [
                  _LegendKey(kind: DotKind.good, label: 'Good'),
                  _LegendKey(kind: DotKind.fair, label: 'Fair'),
                  _LegendKey(kind: DotKind.low, label: 'Low'),
                ],
              ),
              Text(
                controller.momentNote ?? controller.checkInNote ?? '',
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsValueLg,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.acx,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiddayHero extends StatelessWidget {
  const _MiddayHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final energy = controller.energyDay.value;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp6 + TdSize.sp1,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.middayCaption,
          right: TodayMomentsCopy.clock(controller.clock.value),
        ),
        _HeroValue(
          left: _heroNumber(
            controller.energyNow == null ? TodayCopy.dash : '${controller.energyNow}',
          ),
          right: const TdVerdict(
            icon: TdIcons.batteryMedium,
            label: TodayMomentsCopy.plenty,
          ),
        ),
        SizedBox(
          height: TdSize.sp20,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (final waking in _wakingTail(energy))
                TdDot(kind: _energyDotKind(waking)),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp15,
          child: Row(
            spacing: TdSize.sp16,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (controller.energyRecharged != null)
                _Flow(
                  value: '+${controller.energyRecharged}',
                  label: TodayMomentsCopy.recharged,
                ),
              if (controller.energyDrained != null)
                _Flow(
                  value: '\u2212${controller.energyDrained}',
                  label: TodayMomentsCopy.drained,
                ),
            ],
          ),
        ),
        _HeroFoot(
          small: TodayMomentsCopy.sleepRefilledIt,
          note: controller.momentNote,
        ),
      ],
    );
  }

  static List<EnergyWakingDay?> _wakingTail(EnergyDay? energy) {
    final all = energy?.waking30 ?? const <EnergyWakingDay>[];
    final tail = all.length <= 10 ? all : all.sublist(all.length - 10);
    return [
      for (var index = 0; index < 10; index++)
        index < tail.length ? tail[index] : null,
    ];
  }
}

class _Flow extends StatelessWidget {
  const _Flow({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp4,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value,
          style: todaySans(
            size: TdSize.fsBodyLg,
            weight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -0.6,
            height: 1,
          ),
        ),
        Text(label, style: todaySans(size: TdSize.fsTiny, color: td.mut)),
      ],
    );
  }
}

class _WorkoutHero extends StatelessWidget {
  const _WorkoutHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final usual = controller.usualWorkout;
    final resting = controller.day.value?.restingHr?.round();
    final lastLine = StringBuffer();
    final lastAt = usual?.lastAt;
    if (lastAt != null) {
      lastLine.write('Last run ${TodayMomentsCopy.weekday(lastAt)}');
    }
    if (resting != null) {
      if (lastLine.isNotEmpty) lastLine.write(' · ');
      lastLine.write('Resting $resting');
    }
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp24 + TdSize.sp5,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.workoutCaption,
          right: TodayMomentsCopy.clock(controller.clock.value),
        ),
        _HeroValue(
          left: _heroNumber(usual?.name ?? TodayCopy.dash),
          right: SizedBox(
            width: TdSize.sp64 + TdSize.sp64 + TdSize.sp40,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp3,
              children: [
                if (usual != null)
                  Container(
                    height: (TdSize.sp18 + TdSize.sp1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: TdSize.sp8,
                    ),
                    decoration: BoxDecoration(
                      color: td.ac,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: TdSize.sp4,
                      children: [
                        Icon(TdIcons.timer, size: TdSize.sp11, color: td.onac),
                        Text(
                          '${TodayMomentsCopy.usually} ${usual.startClock}',
                          style: todaySans(
                            size: TdSize.fsXs,
                            weight: TdWeight.fwBold,
                            color: td.onac,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (lastLine.isNotEmpty)
                  Text(
                    lastLine.toString(),
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Row(
                spacing: TdSize.sp5,
                children: [
                  for (final band in _readinessTail(controller))
                    Container(
                      width: TdSize.sp10,
                      height: TdSize.sp10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: band == null
                            ? null
                            : switch (band) {
                                ReadinessBand.good => td.dg,
                                ReadinessBand.low => td.dl,
                                ReadinessBand.fair => null,
                              },
                        border: band == ReadinessBand.good
                            ? null
                            : Border.all(
                                color: band == null ? td.dl : td.df,
                                width: TdSize.rHair,
                                strokeAlign: BorderSide.strokeAlignCenter,
                              ),
                      ),
                    ),
                ],
              ),
              Text(
                'Recovery ${controller.readiness ?? TodayCopy.dash}',
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
            ],
          ),
        ),
        const SizedBox(
          height: (TdSize.sp40 + TdSize.sp4),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                flex: 176,
                child: _HeroButton(
                  label: TodayMomentsCopy.startRun,
                  icon: TdIcons.play,
                  accent: true,
                ),
              ),
              Expanded(
                flex: 112,
                child: _HeroButton(
                  label: TodayMomentsCopy.other,
                  icon: TdIcons.listChecks,
                ),
              ),
            ],
          ),
        ),
        _HeroFoot(
          small: TodayMomentsCopy.yourUsualRun,
          note: controller.momentNote,
        ),
      ],
    );
  }

  static List<ReadinessBand?> _readinessTail(TodayController controller) {
    final dots = controller.dots;
    final tail = dots.length <= 10 ? dots : dots.sublist(dots.length - 10);
    return [
      for (var index = 0; index < 10; index++)
        index < tail.length ? tail[index] : null,
    ];
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    this.accent = false,
  });

  final String label;
  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final foreground = accent ? td.onac : td.ink;
    return Container(
      height: (TdSize.sp40 + TdSize.sp4),
      decoration: BoxDecoration(
        color: accent ? td.ac : td.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Icon(icon, size: TdSize.sp18, color: foreground),
          Text(
            label,
            style: todaySans(
              size: TdSize.fsTitleSm,
              weight: TdWeight.fwBold,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _DuringHero extends StatelessWidget {
  const _DuringHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final live = controller.liveWorkout;
    final hr = controller.liveHrBpm;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp40 + TdSize.sp16,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.duringCaption,
          right: live == null
              ? TodayCopy.dash
              : TodayMomentsCopy.phoneGps,
          live: true,
        ),
        _HeroValue(
          left: _heroNumber(
            live == null ? TodayCopy.dash : TodayMomentsCopy.runClock(live.elapsedSec),
          ),
          right: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp4,
            children: [
              Row(
                spacing: TdSize.sp4,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    hr == null ? TodayCopy.dash : '$hr',
                    style: todaySans(
                      size: TdSize.fsH3,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                      letterSpacing: -0.6,
                      height: 1,
                    ),
                  ),
                  Text(
                    TodayMomentsCopy.bpm,
                    style: todaySans(size: TdSize.fsTiny, color: td.mut),
                  ),
                ],
              ),
              Container(
                height: (TdSize.sp18 + TdSize.sp1),
                padding: const EdgeInsets.symmetric(horizontal: TdSize.sp8),
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp4,
                  children: [
                    Icon(TdIcons.heart, size: TdSize.sp11, color: td.onac),
                    Text(
                      'Zone 3',
                      style: todaySans(
                        size: TdSize.fsXs,
                        weight: TdWeight.fwBold,
                        color: td.onac,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp10,
          child: Row(
            spacing: TdSize.sp3,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final zone in const [1, 2, 3, 4, 5])
                Expanded(
                  child: Container(
                    height: switch (zone) {
                      1 || 5 => TdSize.sp4,
                      2 || 4 => TdSize.sp6,
                      _ => TdSize.sp10,
                    },
                    decoration: BoxDecoration(
                      color: zone == 3 ? td.ac : td.well,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp1),
          child: Row(
            spacing: TdSize.sp6,
            children: [
              Expanded(
                child: _Signal(
                  label: TodayMomentsCopy.distance,
                  value: live?.distanceM == null
                      ? TodayCopy.dash
                      : '${(live!.distanceM! / 1000).toStringAsFixed(1)} km',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: TodayMomentsCopy.kcal,
                  value: live?.calories == null
                      ? TodayCopy.dash
                      : '${live!.calories}',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: TodayMomentsCopy.avgBpm,
                  value: live?.avgHr == null ? TodayCopy.dash : '${live!.avgHr}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(
          height: (TdSize.sp40 + TdSize.sp4),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                flex: 176,
                child: _HeroButton(
                  label: TodayMomentsCopy.openRun,
                  icon: TdIcons.maximize2,
                  accent: true,
                ),
              ),
              Expanded(
                flex: 112,
                child: _HeroButton(
                  label: TodayMomentsCopy.pause,
                  icon: TdIcons.pause,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp13,
          child: Text(
            TodayMomentsCopy.distanceNeedsPhone,
            style: todaySans(size: TdSize.fsXs, color: td.mut, height: 1),
          ),
        ),
      ],
    );
  }
}

class _AfterHero extends StatelessWidget {
  const _AfterHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final workout = controller.lastWorkout;
    final resting = controller.day.value?.restingHr?.round();
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp16 + TdSize.sp5,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.afterCaption,
          right: workout == null
              ? TodayCopy.dash
              : 'Ended ${TodayMomentsCopy.clock(workout.endedAt)}',
        ),
        _HeroValue(
          left: Row(
            spacing: TdSize.sp6,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _heroNumber(
                controller.currentHr == null
                    ? TodayCopy.dash
                    : '${controller.currentHr}',
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: TdSize.sp2),
                child: Text(
                  TodayMomentsCopy.bpmNow,
                  style: todaySans(size: TdSize.fsLabel, color: td.mut),
                ),
              ),
            ],
          ),
          right: Container(
            height: (TdSize.sp18 + TdSize.sp1),
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp8),
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp4,
              children: [
                Icon(TdIcons.arrowDownRight, size: TdSize.sp11, color: td.onac),
                Text(
                  TodayMomentsCopy.settling,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.onac,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp1),
          child: Row(
            spacing: TdSize.sp6,
            children: [
              Expanded(
                child: _Signal(
                  label: 'End',
                  value: workout?.maxHr == null
                      ? TodayCopy.dash
                      : '${workout!.maxHr}',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: 'Now',
                  value: controller.currentHr == null
                      ? TodayCopy.dash
                      : '${controller.currentHr}',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: 'Resting',
                  value: resting == null ? TodayCopy.dash : '$resting',
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp8,
          child: Row(
            spacing: TdSize.sp2,
            children: [
              for (final part in const <(int, double, int)>[
                (23, TdSize.sp4, 1),
                (61, TdSize.sp4, 1),
                (110, TdSize.sp8, 3),
                (70, TdSize.sp4, 2),
                (20, TdSize.sp4, 4),
              ])
                Expanded(
                  flex: part.$1,
                  child: Container(
                    height: part.$2,
                    decoration: BoxDecoration(
                      color: switch (part.$3) {
                        3 => td.ac,
                        2 => td.df,
                        4 => td.ink,
                        _ => td.dl,
                      },
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _HeroFoot(
          small: workout == null
              ? ''
              : TodayMomentsCopy.afterLine(
                  workout.durationSec,
                  workout.distanceM,
                  controller.lastWorkoutTopZone,
                ),
          note: controller.momentNote,
        ),
      ],
    );
  }
}

class _EveningHero extends StatelessWidget {
  const _EveningHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final sports = controller.daySportNames;
    final line = sports.isEmpty
        ? ''
        : 'A full day. ${sports.length == 1 ? _sentence(sports.first) : '${_sentence(sports.first)} and ${_sentence(sports.last).toLowerCase()}'}.';
    final bedtime = controller.minutesToBedtime;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp64 + TdSize.sp32 + TdSize.sp5,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.eveningCaption,
          right: TodayMomentsCopy.clock(controller.clock.value),
        ),
        _HeroValue(
          left: _heroNumber(TodayMomentsCopy.grouped(controller.steps)),
          right: controller.stepGoalMet
              ? Container(
                  height: (TdSize.sp18 + TdSize.sp1),
                  padding: const EdgeInsets.symmetric(horizontal: TdSize.sp8),
                  decoration: BoxDecoration(
                    color: td.ac,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp4,
                    children: [
                      Icon(TdIcons.check, size: TdSize.sp11, color: td.onac),
                      Text(
                        TodayMomentsCopy.goalMet,
                        style: todaySans(
                          size: TdSize.fsXs,
                          weight: TdWeight.fwBold,
                          color: td.onac,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp28,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var row = 0; row < 2; row++)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (var column = 0; column < 10; column++)
                      Container(
                        width: TdSize.sp20,
                        height: TdSize.sp20,
                        decoration: BoxDecoration(
                          color: td.dg,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (line.isNotEmpty)
          Text(
            line,
            style: todaySans(
              size: TdSize.fsLabel,
              weight: TdWeight.fwSemibold,
              color: td.ink,
            ),
          ),
        _HeroFoot(
          small: bedtime == null
              ? ''
              : 'Bedtime in ${TodayMomentsCopy.countdown(bedtime)}',
          note: controller.momentNote,
        ),
      ],
    );
  }

  static String _sentence(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

class _NightHero extends StatelessWidget {
  const _NightHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final plan = controller.sleepPlan;
    final planned = controller.plannedSleepMin;
    final wake = controller.usualWake ?? plan?.wakeWeekday;
    final bed = controller.usualBed ?? plan?.bedtime;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp64 + TdSize.sp40 + TdSize.sp4,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        _HeroHead(
          caption: TodayMomentsCopy.nightCaption,
          right: TodayMomentsCopy.clock(controller.clock.value),
        ),
        _HeroValue(
          left: _heroNumber(
            planned == null ? TodayCopy.dash : TodayMomentsCopy.duration(planned),
          ),
          right: Container(
            height: (TdSize.sp24 + TdSize.sp3),
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
            decoration: BoxDecoration(
              color: td.ink,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp4,
              children: [
                Icon(TdIcons.moon, size: TdSize.sp13, color: td.ac),
                Text(
                  TodayMomentsCopy.plan,
                  style: todaySans(
                    size: TdSize.fsSm,
                    weight: TdWeight.fwBold,
                    color: td.bg,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: TdSize.sp14,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp6,
                children: [
                  for (var index = 0; index < 7; index++)
                      Container(
                        width: TdSize.sp14,
                        height: TdSize.sp14,
                        decoration: BoxDecoration(
                          color: td.dg,
                          shape: BoxShape.circle,
                        ),
                      ),
                  Container(
                    width: TdSize.sp14,
                    height: TdSize.sp14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: td.dl,
                        width: TdSize.rHair,
                        strokeAlign: BorderSide.strokeAlignCenter,
                      ),
                    ),
                  ),
                ],
              ),
              if (plan?.bedtime != null)
                Text(
                  '${TodayMomentsCopy.asleepBy} ${plan!.bedtime}',
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                ),
            ],
          ),
        ),
        _HeroFoot(
          small: [
            if (wake != null) 'Wake $wake',
            if (bed != null) 'usual bed $bed',
          ].join(' · '),
          note: controller.momentNote,
        ),
      ],
    );
  }
}

/// One 41 px signal tile: the small label above the value.
class _Signal extends StatelessWidget {
  const _Signal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp8,
        vertical: TdSize.sp5,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp1,
        children: [
          Text(
            label,
            style: todaySans(size: TdSize.fsSm, color: td.mut),
          ),
          Text(
            value,
            style: todaySans(
              size: TdSize.fsBodyLg,
              weight: TdWeight.fwBold,
              color: td.ink,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _verdictIcon(Verdict verdict) => switch (verdict) {
  Verdict.push || Verdict.train => TdIcons.arrowUpRight,
  Verdict.easy => TdIcons.arrowDownRight,
  Verdict.rest => TdIcons.moon,
};

DotKind _dotKind(ReadinessBand? band) => switch (band) {
  ReadinessBand.good => DotKind.good,
  ReadinessBand.fair => DotKind.fair,
  ReadinessBand.low => DotKind.low,
  null => DotKind.empty,
};

DotKind _energyDotKind(EnergyWakingDay? waking) => switch (waking?.classification) {
  EnergyWakingBand.full => DotKind.good,
  EnergyWakingBand.some => DotKind.fair,
  EnergyWakingBand.low => DotKind.low,
  null => DotKind.empty,
};


/// One legend key: the dot and its word.
class _LegendKey extends StatelessWidget {
  const _LegendKey({required this.kind, required this.label});

  final DotKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final filled = kind == DotKind.good || kind == DotKind.low;
    return Row(
      spacing: TdSize.sp5,
      children: [
        Container(
          width: TdSize.sp10,
          height: TdSize.sp10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: kind == DotKind.good
                ? td.ink
                : kind == DotKind.low
                ? td.dl
                : null,
            border: filled
                ? null
                : Border.all(
                    color: kind == DotKind.low ? td.dl : td.df,
                    width: TdSize.rHair,
                    strokeAlign: BorderSide.strokeAlignCenter,
                  ),
          ),
        ),
        Text(
          label,
          style: todaySans(size: TdSize.fsTiny, color: td.mut, height: 1),
        ),
      ],
    );
  }
}
