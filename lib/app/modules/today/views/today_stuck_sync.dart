// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The four stuck-sync pages OpenPencil draws (`today/stuck-sync` 00-03).
enum TodayStuckSyncVariant { waiting, retrying, syncFailed, strapNotConnected }

/// The top bar the stuck-sync frames draw: the day, the bell and the strap
/// chip that opens Strap.
class TodayStuckTopBar extends StatelessWidget {
  const TodayStuckTopBar({
    super.key,
    required this.controller,
    required this.state,
    this.onOpenStrap,
  });

  final TodayController controller;
  final TodayPageState state;
  final VoidCallback? onOpenStrap;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final visual = _stuckChipVisual(context, controller, state);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp6,
        TdSize.sp4,
        TdSize.sp6,
        0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            controller.title,
            style: todaySans(
              size: TdSize.fsTitleSm,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              Icon(TdIcons.bell, size: 17, color: td.ink),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenStrap,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp6,
                  children: [
                    if (visual.icon != null)
                      Icon(visual.icon, size: TdSize.sp14, color: visual.color)
                    else
                      Container(
                        width: TdSize.sp8,
                        height: TdSize.sp8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: visual.color,
                        ),
                      ),
                    Text(
                      visual.label,
                      style: todaySans(
                        size: TdSize.fsLabel,
                        weight: TdWeight.fwMedium,
                        color: td.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChipVisual {
  const _ChipVisual(this.label, this.color, {this.icon});

  final String label;
  final Color color;
  final IconData? icon;
}

_ChipVisual _stuckChipVisual(
  BuildContext context,
  TodayController controller,
  TodayPageState state,
) {
  final td = context.td;
  switch (state) {
    case TodayPageState.waitingForSync:
    case TodayPageState.syncFailed:
      return _ChipVisual(TodayCopy.notSyncedChip, td.ac);
    case TodayPageState.retrying:
      return _ChipVisual(TodayCopy.syncingChip, td.ac);
    case TodayPageState.strapNotConnected:
      return _chipVisualFor(
        context,
        controller,
        controller.strapChipState == TodayStrapChipState.awaySeen
            ? TodayStrapChipState.awaySeen
            : TodayStrapChipState.awayNeverSeen,
      );
    default:
      return _chipVisualFor(context, controller, controller.strapChipState);
  }
}

_ChipVisual _chipVisualFor(
  BuildContext context,
  TodayController controller,
  TodayStrapChipState state,
) {
  final td = context.td;
  final battery = controller.batteryPercent.value;
  return switch (state) {
    TodayStrapChipState.connected => _ChipVisual(
      TodayCopy.percent(battery),
      td.ink,
    ),
    TodayStrapChipState.lowBattery => _ChipVisual(
      TodayCopy.percent(battery),
      td.ac,
    ),
    TodayStrapChipState.charging => _ChipVisual(
      TodayCopy.chargingPercent(battery),
      td.acx,
      icon: TdIcons.zap,
    ),
    TodayStrapChipState.batteryUnknown => _ChipVisual(
      'Connected',
      td.dim,
    ),
    TodayStrapChipState.syncFailing => _ChipVisual(
      TodayCopy.notSyncedChip,
      td.ac,
    ),
    TodayStrapChipState.syncing => _ChipVisual(TodayCopy.syncingChip, td.ac),
    TodayStrapChipState.awaySeen => _ChipVisual(
      TodayCopy.ago(controller.sinceLastSync),
      td.df,
    ),
    TodayStrapChipState.awayNeverSeen => _ChipVisual(
      TodayCopy.notConnectedChip,
      td.df,
    ),
    TodayStrapChipState.connecting => _ChipVisual(
      TodayCopy.connectingChip,
      td.dim,
    ),
    TodayStrapChipState.noStrapPaired => _ChipVisual(
      TodayCopy.noStrapChip,
      td.dim,
    ),
  };
}

/// The body of one stuck-sync frame.
class TodayStuckSyncBody extends StatelessWidget {
  const TodayStuckSyncBody({
    super.key,
    required this.controller,
    required this.variant,
    this.onSync,
    this.onOpenNight,
  });

  final TodayController controller;
  final TodayStuckSyncVariant variant;
  final VoidCallback? onSync;
  final VoidCallback? onOpenNight;

  bool get _waiting =>
      variant == TodayStuckSyncVariant.waiting ||
      variant == TodayStuckSyncVariant.retrying;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final children = _waiting ? _waitingCards(context) : _notSyncedCards(context);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: children,
      ),
    );
  }

  List<Widget> _waitingCards(BuildContext context) {
    final retrying = variant == TodayStuckSyncVariant.retrying;
    return [
      _OnStrapHero(
        controller: controller,
        retrying: retrying,
        onSync: onSync,
      ),
      const _StuckBodyCard(
        caption: TodayCopy.bodyThisMorning,
        right: TodayCopy.waiting,
      ),
      _LastNightRow(
        label: retrying
            ? TodayCopy.syncingEllipsis
            : TodayCopy.stillOnStrap,
        onTap: onOpenNight,
      ),
    ];
  }

  List<Widget> _notSyncedCards(BuildContext context) {
    final cutoff = controller.lastSyncedAt.value;
    final cutoffLabel = cutoff == null
        ? formatChartTime(controller.clock.value)
        : formatChartTime(cutoff);
    return [
      _NotSyncedHero(
        controller: controller,
        cutoffLabel: cutoffLabel,
        onSync: onSync,
      ),
      _StuckStepsCard(controller: controller, cutoffLabel: cutoffLabel),
      _StuckBodyCard(
        caption: TodayCopy.body,
        right: TodayCopy.upTo(cutoffLabel),
      ),
      if (variant == TodayStuckSyncVariant.syncFailed)
        _StuckPair(
          controller: controller,
          onOpenRecovery: null,
          onOpenNight: onOpenNight,
        ),
    ];
  }
}

class _OnStrapHero extends StatelessWidget {
  const _OnStrapHero({
    required this.controller,
    required this.retrying,
    this.onSync,
  });

  final TodayController controller;
  final bool retrying;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayCopy.lastNight),
              Text(
                formatChartTime(controller.clock.value),
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp64,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              TodayCopy.onStrap,
              style: todaySans(
                size: TdSize.fsNum52,
                weight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -1.6,
                height: 0.9,
              ),
            ),
          ),
        ),
        Text(
          retrying
              ? TodayCopy.pullingLastNight
              : TodayCopy.keepNearPhone,
          style: todaySans(
            size: TdSize.fsLabel,
            weight: TdWeight.fwSemibold,
            color: td.ink,
          ),
        ),
        SizedBox(height: TdSize.sp64 + TdSize.sp12, child: _StuckDots(controller: controller)),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: retrying
                ? [
                    _SyncProgress(run: controller.syncRun, dots: controller.syncDots),
                    const TdHandNote(
                      TodayCopy.hangOn,
                      size: TdHandNoteSize.compact,
                    ),
                  ]
                : [
                    Text(
                      TodayCopy.lastTried(_lastTriedLabel(controller)),
                      style: todaySans(size: TdSize.fsXs, color: td.mut),
                    ),
                    _SyncNowAction(onTap: onSync),
                  ],
          ),
        ),
      ],
    );
  }
}

class _NotSyncedHero extends StatelessWidget {
  const _NotSyncedHero({
    required this.controller,
    required this.cutoffLabel,
    this.onSync,
  });

  final TodayController controller;
  final String cutoffLabel;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayCopy.notSyncedCaps),
              Text(
                formatChartTime(controller.clock.value),
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                cutoffLabel,
                style: todaySans(
                  size: TdSize.fsDisplaySm,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -2.4,
                  height: 0.9,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp3,
                  horizontal: TdSize.sp8,
                ),
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp4,
                  children: [
                    Icon(TdIcons.hourglass, size: TdSize.sp11, color: td.ink),
                    Text(
                      TodayCopy.syncSpan(controller.sinceLastSync),
                      style: todaySans(
                        size: TdSize.fsXs,
                        weight: TdWeight.fwBold,
                        color: td.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          TodayCopy.dataSince(cutoffLabel),
          style: todaySans(
            size: TdSize.fsLabel,
            weight: TdWeight.fwSemibold,
            color: td.ink,
          ),
        ),
        SizedBox(height: TdSize.sp64 + TdSize.sp12, child: _StuckDots(controller: controller)),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                TodayCopy.lastTried(_lastTriedLabel(controller)),
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
              _SyncNowAction(onTap: onSync),
            ],
          ),
        ),
      ],
    );
  }
}

String? _lastTriedLabel(TodayController controller) {
  final at = controller.lastTriedAt;
  return at == null ? null : formatChartTime(at);
}

class _SyncNowAction extends StatelessWidget {
  const _SyncNowAction({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp7,
          horizontal: TdSize.sp11,
        ),
        decoration: BoxDecoration(
          color: td.ink,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          TodayCopy.syncNow,
          style: todaySans(
            size: TdSize.fsXs,
            weight: TdWeight.fwBold,
            color: td.bg,
          ),
        ),
      ),
    );
  }
}

class _SyncProgress extends StatelessWidget {
  const _SyncProgress({required this.run, required this.dots});

  final SyncRunSnapshot run;
  final int dots;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            for (var index = 0; index < TodayController.syncDotCount; index++)
              Container(
                width: TdSize.sp8,
                height: TdSize.sp8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index < dots ? td.ac : null,
                  border: index < dots
                      ? null
                      : Border.all(
                          color: td.dl,
                          width: TdSize.sp1,
                          strokeAlign: BorderSide.strokeAlignCenter,
                        ),
                ),
              ),
          ],
        ),
        Text(
          TodayCopy.syncingUnits(run),
          maxLines: 1,
          style: todaySans(
            size: TdSize.fsXs,
            weight: TdWeight.fwBold,
            color: td.ink,
          ),
        ),
      ],
    );
  }
}

class _StuckDots extends StatelessWidget {
  const _StuckDots({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final dots = controller.dots;
    final today = dots.length - 1;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var column = 0; column < 10; column++)
                if (row * 10 + column < dots.length)
                  TdDot(
                    kind: row * 10 + column == today
                        ? DotKind.pending
                        : _dotKind(dots[row * 10 + column]),
                  ),
            ],
          ),
      ],
    );
  }

  static DotKind _dotKind(ReadinessBand? band) => switch (band) {
    ReadinessBand.good => DotKind.good,
    ReadinessBand.fair => DotKind.fair,
    ReadinessBand.low => DotKind.low,
    null => DotKind.empty,
  };
}

class _StuckBodyCard extends StatelessWidget {
  const _StuckBodyCard({required this.caption, required this.right});

  final String caption;
  final String right;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp5,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TodayCaption(caption),
              Text(
                right,
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwBold,
                  color: td.mut,
                ),
              ),
            ],
          ),
        ),
        Row(
          spacing: TdSize.sp6,
          children: [
            for (final vital in TodayVital.values)
              Expanded(
                child: TdSignal(
                  size: SignalSize.compact,
                  label: TodayCopy.vitalLabel(vital.name),
                  tone: SignalTone.missing,
                  outlineColor: td.dl,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LastNightRow extends StatelessWidget {
  const _LastNightRow({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final row = TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      gap: 0,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.moon, size: TdSize.sp14, color: td.acx),
            const TodayCaption(TodayCopy.lastNightCaption),
            const Spacer(),
            Text(
              label,
              style: todaySans(
                size: TdSize.fsSm,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
            Icon(TdIcons.chevronRight, size: TdSize.sp14, color: td.mut),
          ],
        ),
      ],
    );
    final tap = onTap;
    if (tap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: row,
    );
  }
}

class _StuckStepsCard extends StatelessWidget {
  const _StuckStepsCard({required this.controller, required this.cutoffLabel});

  final TodayController controller;
  final String cutoffLabel;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final hourly = controller.stepsDay.value?.hourly ?? const <int>[];
    final columns = <int>[
      for (var hour = 0; hour < 14; hour++)
        hour < hourly.length ? hourly[hour] : 0,
    ];
    var peak = 0;
    for (final value in columns) {
      if (value > peak) peak = value;
    }
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.stepsCaption),
              Text(
                TodayCopy.goalLine(controller.stepsGoal),
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp8,
            children: [
              Text(
                TodayCopy.stepsValue(controller.steps),
                style: todaySans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              Text(
                TodayCopy.upTo(cutoffLabel),
                style: todaySans(size: TdSize.fsTiny, color: td.mut),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp26,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              for (final value in columns)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: TdSize.sp2,
                    children: [
                      for (
                        var dot = 0;
                        dot <
                            (value <= 0
                                ? 1
                                : (1 + (value * 2 / (peak <= 0 ? 1 : peak)).ceil())
                                      .clamp(1, 3));
                        dot++
                      )
                        Container(
                          width: TdSize.sp5,
                          height: TdSize.sp5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: value <= 0 ? td.well : td.dg,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StuckPair extends StatelessWidget {
  const _StuckPair({
    required this.controller,
    this.onOpenRecovery,
    this.onOpenNight,
  });

  final TodayController controller;
  final VoidCallback? onOpenRecovery;
  final VoidCallback? onOpenNight;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenRecovery,
            child: _RecoveryMiniCard(controller: controller),
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenNight,
            child: _LastNightMiniCard(controller: controller),
          ),
        ),
      ],
    );
  }
}

class _RecoveryMiniCard extends StatelessWidget {
  const _RecoveryMiniCard({required this.controller});

  final TodayController controller;

  static const double _height = 110;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final verdict = controller.verdict;
    final dots = controller.dots.isEmpty
        ? const <ReadinessBand?>[]
        : controller.dots.sublist(
            controller.dots.length > 7 ? controller.dots.length - 7 : 0,
          );
    return TodayCard(
      height: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.recoveryCaption),
              Icon(TdIcons.arrowUpRight, size: TdSize.sp13, color: td.acx),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp4,
          children: [
            Text(
              controller.readiness == null ? TodayCopy.dash : '${controller.readiness}',
              style: todaySans(
                size: TdSize.fsH3,
                weight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -0.6,
                height: 1,
              ),
            ),
            Text(
              verdict?.label ?? TodayCopy.dash,
              style: todaySans(size: TdSize.fsTiny, color: td.mut, height: 1.6),
            ),
          ],
        ),
        Row(
          spacing: TdSize.sp6,
          children: [
            for (final band in dots)
              TdDot(kind: _dotKind(band), size: TdSize.sp10),
          ],
        ),
        Text(
          TodayCopy.usualStanding(verdict?.label),
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }

  static DotKind _dotKind(ReadinessBand? band) => switch (band) {
    ReadinessBand.good => DotKind.good,
    ReadinessBand.fair => DotKind.fair,
    ReadinessBand.low => DotKind.low,
    null => DotKind.empty,
  };
}

class _LastNightMiniCard extends StatelessWidget {
  const _LastNightMiniCard({required this.controller});

  final TodayController controller;

  static const double _height = 110;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final session = controller.mainSleep;
    return TodayCard(
      height: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp18 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.lastNightCaption),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp3,
                  horizontal: TdSize.sp8,
                ),
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  controller.sleepScore == null
                      ? TodayCopy.dash
                      : '${controller.sleepScore}',
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          TodayCopy.sleepDuration(session?.totalMins),
          style: todaySans(
            size: TdSize.fsH3,
            weight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -0.6,
            height: 1,
          ),
        ),
        if (session != null)
          TodayStageStrip(session: session, small: true)
        else
          const SizedBox(height: TdSize.sp12),
        Text(
          session == null
              ? TodayCopy.dash
              : '${formatChartTime(session.startedAt)}'
                    '${TodayCopy.range}'
                    '${formatChartTime(session.endedAt)}',
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}
