// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/morning_summary_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// How short a night has to be for its row to read as a hurt against the
/// plan; a few minutes under stays quiet.
const int _shortHurtMin = 10;

/// Sleep › Morning summary: one night against its plan, the deltas, what the
/// strap alarm did and the last seven nights.
class MorningSummaryView extends GetView<MorningSummaryController> {
  const MorningSummaryView({super.key});

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        final short =
            state == MorningSummaryPageState.missed ||
            state == MorningSummaryPageState.aLittleShort;
        return DayTone(
          state: short ? TdDayState.off : TdDayState.on,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const _Header(),
              _Hero(controller: controller, state: state),
              _PlanCard(controller: controller),
              _BuzzCard(controller: controller),
              _StreakRow(nights: controller.weekNights),
              if (controller.note != null) TdHandNote(controller.note!),
              const Spacer(),
              _Action(controller: controller, state: state),
            ],
          ),
        );
      }),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp2,
          TdSize.sp4,
          TdSize.sp2,
          TdSize.sp2,
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: Get.back<void>,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.card,
                  borderRadius: BorderRadius.circular(TdSize.rButton),
                ),
                child: Icon(TdIcons.chevronLeft, size: 18, color: td.ink),
              ),
            ),
            Expanded(
              child: Text(
                MorningSummaryCopy.title,
                maxLines: 1,
                softWrap: false,
                style: _sans(
                  size: TdSize.fsTitle,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final MorningSummaryController controller;
  final MorningSummaryPageState state;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final shortfall = controller.shortfallMin;
    final sub = state == MorningSummaryPageState.wokeBeforeAlarm
        ? MorningSummaryCopy.upBeforeAlarm(
            controller.wakeActual ?? MorningSummaryCopy.missing,
            controller.wakePlan ?? MorningSummaryCopy.missing,
          )
        : MorningSummaryCopy.need(controller.needMin);
    final pill = state == MorningSummaryPageState.hitThePlan
        ? MorningSummaryCopy.planHit
        : (shortfall != null && shortfall > 0
              ? MorningSummaryCopy.short(shortfall)
              : null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 72,
            child: Text(
              MorningSummaryCopy.duration(controller.asleepMin),
              maxLines: 1,
              softWrap: false,
              style: _sans(
                size: TdSize.fsNum72,
                weight: TdWeight.fwBold,
                color: td.ink,
                height: 1,
                letterSpacing: -3.5,
              ),
            ),
          ),
          const SizedBox(height: TdSize.sp6),
          SizedBox(
            height: 27,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Text(sub, style: _sans(color: td.mut)),
                if (pill != null) TdPill(label: pill),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.controller});

  final MorningSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp6),
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: Text(
                    MorningSummaryCopy.dayLabel(controller.dayKey.value),
                    style: _sans(
                      size: TdSize.fsCaption,
                      weight: TdWeight.fwMedium,
                      color: td.mut,
                      letterSpacing: TdSize.lsCaps,
                    ),
                  ),
                ),
                _columnCaption(MorningSummaryCopy.planCaption, td.mut),
                _columnCaption(MorningSummaryCopy.nightCaption, td.mut),
                const SizedBox(width: 52),
              ],
            ),
          ),
          _CompareRow(
            label: MorningSummaryCopy.bed,
            plan: controller.bedPlan,
            night: controller.bedActual,
            delta: controller.bedDeltaMin,
            hurt:
                (controller.bedDeltaMin ?? 0) >=
                MorningSummaryController.lateNightMin,
          ),
          _CompareRow(
            label: MorningSummaryCopy.wake,
            plan: controller.wakePlan,
            night: controller.wakeActual,
            delta: controller.wakeDeltaMin,
            hurt:
                (controller.wakeDeltaMin ?? 0) >=
                MorningSummaryController.lateNightMin,
          ),
          _CompareRow(
            label: MorningSummaryCopy.slept,
            plan: MorningSummaryCopy.duration(controller.needMin),
            night: MorningSummaryCopy.duration(controller.asleepMin),
            delta: controller.asleepDeltaMin,
            hurt: (controller.asleepDeltaMin ?? 0) <= -_shortHurtMin,
          ),
        ],
      ),
    );
  }

  static Widget _columnCaption(String text, Color color) => SizedBox(
    width: 62,
    child: Text(
      text,
      textAlign: TextAlign.right,
      style: _sans(
        size: TdSize.fsCaption,
        color: color,
        letterSpacing: TdSize.lsCaps,
      ),
    ),
  );
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.plan,
    required this.night,
    required this.delta,
    required this.hurt,
  });

  final String label;
  final String? plan;
  final String? night;
  final int? delta;
  final bool hurt;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 49,
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
      foregroundDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: td.line, width: 1)),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Text(
              label,
              style: _sans(
                size: TdSize.fsBodyLg,
                weight: TdWeight.fwMedium,
                color: td.ink,
              ),
            ),
          ),
          _value(plan ?? MorningSummaryCopy.missing, TdSize.fsLabel, td.mut),
          _value(
            night ?? MorningSummaryCopy.missing,
            TdSize.fsTitleSm,
            td.ink,
            weight: TdWeight.fwBold,
          ),
          if (delta == null)
            const SizedBox(width: 52)
          else
            TdPill(
              label: MorningSummaryCopy.delta(delta!),
              tone: hurt ? PillTone.accent : PillTone.well,
            ),
        ],
      ),
    );
  }

  static Widget _value(
    String text,
    double size,
    Color color, {
    FontWeight weight = TdWeight.fwRegular,
  }) => SizedBox(
    width: 62,
    child: Text(
      text,
      textAlign: TextAlign.right,
      style: _sans(size: size, weight: weight, color: color),
    ),
  );
}

class _BuzzCard extends StatelessWidget {
  const _BuzzCard({required this.controller});

  final MorningSummaryController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final firedAt = controller.alarmFiredAt;
    final stoppedAt = controller.alarmStoppedAt;
    final title = firedAt == null
        ? MorningSummaryCopy.buzzSet(
            controller.wakePlan ?? MorningSummaryCopy.missing,
          )
        : MorningSummaryCopy.buzzFired(formatChartTime(firedAt));
    final line = stoppedAt == null
        ? MorningSummaryCopy.alarmStaysSet
        : MorningSummaryCopy.stopLine(
            formatChartTime(stoppedAt),
            controller.stopTaps,
          );
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            spacing: TdSize.sp10,
            children: [
              Icon(TdIcons.vibrate, size: 20, color: td.acx),
              Text(
                title,
                style: _sans(
                  size: TdSize.fsBodyLg,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
          Text(
            line,
            style: _sans(size: TdSize.fsLabel, color: td.mut),
          ),
        ],
      ),
    );
  }
}

class _StreakRow extends StatelessWidget {
  const _StreakRow({required this.nights});

  final List<SleepPlanNight?> nights;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 21,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp2,
          horizontal: TdSize.sp6,
        ),
        child: Row(
          children: [
            Text(
              MorningSummaryCopy.lastSeven,
              style: _sans(size: TdSize.fsLabel, color: td.mut),
            ),
            const Spacer(),
            Row(
              spacing: TdSize.sp8,
              children: [
                for (final night in nights)
                  TdDot(kind: _dotKind(night), size: 16),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static DotKind _dotKind(SleepPlanNight? night) => switch (night?.result) {
    'hit' => DotKind.good,
    'near' => DotKind.fair,
    'miss' => DotKind.low,
    _ => DotKind.empty,
  };
}

class _Action extends StatelessWidget {
  const _Action({required this.controller, required this.state});

  final MorningSummaryController controller;
  final MorningSummaryPageState state;

  @override
  Widget build(BuildContext context) {
    if (state == MorningSummaryPageState.failed) {
      return TdButton(
        label: MorningSummaryCopy.retry,
        icon: TdIcons.refreshCw,
        onPressed: controller.retry,
      );
    }
    if (state == MorningSummaryPageState.missed ||
        state == MorningSummaryPageState.aLittleShort) {
      return TdButton(
        label: MorningSummaryCopy.windDownEarlier,
        icon: TdIcons.sunset,
        onPressed: () => Get.toNamed<void>(Routes.windDown),
      );
    }
    return TdButton(
      label: MorningSummaryCopy.openNight,
      icon: TdIcons.moon,
      kind: ButtonKind.secondary,
      onPressed: () => Get.toNamed<void>(Routes.night(controller.dayKey.value)),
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
