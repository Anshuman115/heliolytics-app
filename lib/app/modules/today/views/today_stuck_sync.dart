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

/// The two waiting pages OpenPencil draws (`today/stuck-sync` 00-01). A day
/// with data keeps its cards under the sync-failed banner instead.
enum TodayStuckSyncVariant { waiting, retrying }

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
      final chip = controller.strapChipState;
      if (chip == TodayStrapChipState.bluetoothOff) {
        return _chipVisualFor(context, controller, chip);
      }
      return _ChipVisual(TodayCopy.notSyncedChip, td.ac);
    case TodayPageState.retrying:
      return _ChipVisual(TodayCopy.syncingChip, td.ac);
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
    TodayStrapChipState.bluetoothOff => _ChipVisual(
      TodayCopy.bluetoothOffChip,
      td.ac,
    ),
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

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: _waitingCards(context),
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
