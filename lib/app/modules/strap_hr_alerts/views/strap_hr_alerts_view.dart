// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/views/strap_hr_alerts_copy.dart';

/// Strap › Heart-rate alerts: the band the strap buzzes outside, the low and
/// high thresholds, and the measuring interval they need.
class StrapHrAlertsView extends GetView<StrapHrAlertsController> {
  const StrapHrAlertsView({super.key});

  static const Set<StrapHrAlertsPageState> _offTone = {
    StrapHrAlertsPageState.saveFailed,
    StrapHrAlertsPageState.intervalTooSparse,
    StrapHrAlertsPageState.readFailed,
    StrapHrAlertsPageState.strapOffline,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final sheet = controller.intervalSheetOpen.value;
      return DayTone(
        state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  const StrapHeader(title: StrapHrAlertsCopy.title),
                  if (state == StrapHrAlertsPageState.readFailed)
                    TdBanner(
                      icon: TdIcons.refreshCw,
                      title: StrapHrAlertsCopy.couldNotRead,
                      subtitle: StrapHrAlertsCopy.didNotAnswer,
                      actionLabel: StrapHrAlertsCopy.tryAgain,
                      onAction: controller.load,
                    ),
                  if (state == StrapHrAlertsPageState.intervalTooSparse)
                    TdBanner(
                      icon: TdIcons.pause,
                      title: StrapHrAlertsCopy.alertsPaused,
                      subtitle: StrapHrAlertsCopy.needsContinuous,
                      actionLabel: StrapHrAlertsCopy.change,
                      onAction: controller.openInterval,
                    ),
                  if (state == StrapHrAlertsPageState.strapOffline)
                    TdBanner(
                      icon: TdIcons.bluetoothOff,
                      title: StrapHrAlertsCopy.disconnectedTitle,
                      subtitle: StrapHrAlertsCopy.showingLine(
                        controller.lastReadAt.value == null
                            ? null
                            : StrapHrAlertsCopy.shortAge(
                                controller.lastReadAt.value!,
                                controller.now,
                              ),
                      ),
                      actionLabel: controller.connecting.value
                          ? StrapHrAlertsCopy.connecting
                          : StrapHrAlertsCopy.connect,
                      onAction: () => unawaited(controller.connect()),
                    ),
                  _Hero(controller: controller, state: state),
                  _BandCard(controller: controller, state: state),
                  _ThresholdsCard(controller: controller, state: state),
                  if (state != StrapHrAlertsPageState.reading &&
                      state != StrapHrAlertsPageState.readFailed)
                    _MeasuringCard(controller: controller, state: state),
                  if (state != StrapHrAlertsPageState.reading &&
                      state != StrapHrAlertsPageState.readFailed)
                    _IrregularRhythmCard(controller: controller),
                  const Spacer(),
                  if (state == StrapHrAlertsPageState.reading) ...[
                    const _LoadingDots(),
                    const SizedBox(height: TdSize.sp12),
                    const _FinePrint(StrapHrAlertsCopy.readingStrap),
                    _actions(state),
                  ] else if (state == StrapHrAlertsPageState.readFailed) ...[
                    const Center(
                      child: TdHandNote(
                        StrapHrAlertsCopy.noAnswer,
                        size: TdHandNoteSize.h2,
                      ),
                    ),
                    _actions(state),
                  ] else ...[
                    _finePrint(state),
                    _actions(state),
                  ],
                ],
              ),
            ),
            if (sheet) _IntervalSheet(controller: controller),
            if (state == StrapHrAlertsPageState.saved)
              Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 78,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.dismissSaved,
                  child: const SizedBox(
                    height: 46,
                    child: TdToast(
                      icon: TdIcons.check,
                      label: StrapHrAlertsCopy.savedToast,
                      size: TdToastSize.card,
                    ),
                  ),
                ),
              ),
            if (controller.afFailed.value &&
                state != StrapHrAlertsPageState.saveFailed)
              const Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 78,
                child: SizedBox(
                  height: 46,
                  child: TdToast(
                    icon: TdIcons.triangleAlert,
                    label: StrapHrAlertsCopy.saveFailedToast,
                    size: TdToastSize.card,
                  ),
                ),
              ),
            if (state == StrapHrAlertsPageState.saveFailed)
              const Positioned(
                left: TdSize.sp16 + TdSize.sp20,
                right: TdSize.sp16 + TdSize.sp20,
                bottom: 78,
                child: SizedBox(
                  height: 46,
                  child: TdToast(
                    icon: TdIcons.triangleAlert,
                    label: StrapHrAlertsCopy.saveFailedToast,
                    size: TdToastSize.card,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _finePrint(StrapHrAlertsPageState state) {
    final text = switch (state) {
      StrapHrAlertsPageState.intervalTooSparse =>
        StrapHrAlertsCopy.heartRateStillLogs,
      StrapHrAlertsPageState.strapOffline => StrapHrAlertsCopy.connectToChange,
      _ => StrapHrAlertsCopy.alertsNeed,
    };
    return _FinePrint(text);
  }

  Widget _actions(StrapHrAlertsPageState state) {
    if (state == StrapHrAlertsPageState.readFailed) {
      return TdButton(
        label: StrapHrAlertsCopy.tryAgain,
        icon: TdIcons.refreshCw,
        onPressed: controller.load,
      );
    }
    if (state == StrapHrAlertsPageState.saving) {
      return const TdButton(
        label: StrapHrAlertsCopy.saving,
        icon: TdIcons.loader,
        kind: ButtonKind.secondary,
        disabled: true,
      );
    }
    if (state == StrapHrAlertsPageState.saveFailed) {
      return TdButton(
        label: StrapHrAlertsCopy.retrySave,
        icon: TdIcons.refreshCw,
        onPressed: () => unawaited(controller.retrySave()),
      );
    }
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final reading = state == StrapHrAlertsPageState.reading;
    if (offline || reading) {
      return const Opacity(
        opacity: 0.45,
        child: TdButton(
          label: StrapHrAlertsCopy.saveToStrap,
          icon: TdIcons.check,
          disabled: true,
        ),
      );
    }
    return TdButton(
      label: StrapHrAlertsCopy.saveToStrap,
      icon: TdIcons.check,
      onPressed: () => unawaited(controller.save()),
    );
  }
}

/// The 10 px line under the measuring card.
class _FinePrint extends StatelessWidget {
  const _FinePrint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}

/// The band hero: the thresholds, or the off, paused and missing forms.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final reading = state == StrapHrAlertsPageState.reading;
    final failed = state == StrapHrAlertsPageState.readFailed;
    final off = state == StrapHrAlertsPageState.off;
    final paused = state == StrapHrAlertsPageState.intervalTooSparse;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final muted = off || paused || offline;
    final (
      String hero,
      String chip,
      IconData chipIcon,
      PillTone chipTone,
    ) = switch (state) {
      StrapHrAlertsPageState.off => (
        StrapHrAlertsCopy.offHero,
        StrapHrAlertsCopy.noHeartAlerts,
        TdIcons.heartOff,
        PillTone.well,
      ),
      StrapHrAlertsPageState.intervalTooSparse => (
        StrapHrAlertsCopy.pausedHero,
        StrapHrAlertsCopy.noBuzz,
        TdIcons.heartOff,
        PillTone.well,
      ),
      StrapHrAlertsPageState.readFailed => (
        '',
        StrapHrAlertsCopy.notReadChip,
        TdIcons.heartPulse,
        PillTone.well,
      ),
      StrapHrAlertsPageState.strapOffline => (
        StrapHrAlertsCopy.band(
          controller.lowBpm.value,
          controller.highBpm.value,
        ),
        StrapHrAlertsCopy.lastRead,
        TdIcons.heartPulse,
        PillTone.well,
      ),
      _ => (
        StrapHrAlertsCopy.band(
          controller.lowBpm.value,
          controller.highBpm.value,
        ),
        StrapHrAlertsCopy.buzzOutsideBand,
        TdIcons.heartPulse,
        PillTone.accent,
      ),
    };
    final heroSize = paused ? TdSize.fsNum56 : TdSize.fsDisplaySm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        if (reading) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: _Skeleton(width: 230, height: 56, radius: TdSize.rTile),
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: _Skeleton(width: 130, height: 24, radius: TdSize.rPill),
          ),
        ] else if (failed) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: _Missing(width: 230, height: 56, radius: TdSize.r8),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TdPill(
              label: chip,
              icon: chipIcon,
              tone: chipTone,
              labelColor: colors.mut,
            ),
          ),
        ] else ...[
          SizedBox(
            height: heroSize,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp8,
              children: [
                Flexible(
                  child: Text(
                    hero,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: heroSize,
                      fontWeight: TdWeight.fwBold,
                      letterSpacing: -2.5,
                      color: muted ? colors.dim : colors.ink,
                      height: 1,
                    ),
                  ),
                ),
                if (!off && !paused)
                  Padding(
                    padding: const EdgeInsets.only(bottom: TdSize.sp8),
                    child: Text(
                      StrapHrAlertsCopy.bpm,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsTitle,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 22 / TdSize.fsTitle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 29,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TdPill(
                label: chip,
                icon: chipIcon,
                tone: chipTone,
                labelColor: muted || failed ? colors.mut : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The band track card: the range head, the track, and the scale.
class _BandCard extends StatelessWidget {
  const _BandCard({required this.controller, required this.state});

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final reading = state == StrapHrAlertsPageState.reading;
    final failed = state == StrapHrAlertsPageState.readFailed;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final hasBand =
        state != StrapHrAlertsPageState.off &&
        state != StrapHrAlertsPageState.intervalTooSparse &&
        !reading &&
        !failed &&
        controller.lowBpm.value > 0 &&
        controller.highBpm.value > 0;
    final min = controller.bandMin;
    final max = controller.bandMax;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            children: [
              Text(
                StrapHrAlertsCopy.bandCaption,
                style: _caption(colors.mut, TdWeight.fwMedium),
              ),
              const Spacer(),
              Text(
                reading
                    ? StrapHrAlertsCopy.reading
                    : failed
                    ? StrapHrAlertsCopy.notRead
                    : StrapHrAlertsCopy.bandRange(min, max),
                style: _caption(colors.mut, TdWeight.fwRegular),
              ),
            ],
          ),
          if (reading)
            const _Skeleton(width: 288, height: 18, radius: TdSize.rPill)
          else if (failed)
            const _Missing(width: 288, height: 18, radius: TdSize.rPill)
          else
            _BandTrack(
              min: min,
              max: max,
              low: controller.lowBpm.value,
              high: controller.highBpm.value,
              showBand: hasBand,
              offline: offline,
            ),
          if (!reading && !failed)
            Row(
              children: [
                Text('$min', style: _caption(colors.mut, TdWeight.fwRegular)),
                const Spacer(),
                Text(
                  StrapHrAlertsCopy.bandMidLabel(min, max),
                  style: _caption(colors.mut, TdWeight.fwRegular),
                ),
                const Spacer(),
                Text('$max', style: _caption(colors.mut, TdWeight.fwRegular)),
              ],
            ),
        ],
      ),
    );
  }

  TextStyle _caption(Color color, FontWeight weight) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: weight,
    letterSpacing: TdSize.lsCaps,
    color: color,
    height: 14 / TdSize.fsCaption,
  );
}

/// The 40-200 track: a well base, the accent band between the thresholds,
/// and a handle on each threshold.
class _BandTrack extends StatelessWidget {
  const _BandTrack({
    required this.min,
    required this.max,
    required this.low,
    required this.high,
    required this.showBand,
    required this.offline,
  });

  final int min;
  final int max;
  final int low;
  final int high;
  final bool showBand;
  final bool offline;

  double _x(int value) {
    final span = (max - min).toDouble();
    if (span <= 0) return 0;
    return ((value - min) / span).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 34,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final lowX = _x(low) * width;
          final highX = _x(high) * width;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 8,
                child: Container(
                  height: 18,
                  decoration: BoxDecoration(
                    color: colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
              ),
              if (showBand)
                Positioned(
                  left: lowX,
                  width: (highX - lowX).clamp(0.0, width),
                  top: 8,
                  child: Container(
                    height: 18,
                    decoration: BoxDecoration(
                      color: colors.ac,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  ),
                ),
              if (showBand) ...[
                Positioned(
                  left: lowX - 12,
                  top: 5,
                  child: _Handle(colors: colors),
                ),
                Positioned(
                  left: highX - 12,
                  top: 5,
                  child: _Handle(colors: colors),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.colors});

  final TdColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: colors.card,
        shape: BoxShape.circle,
        border: Border.all(color: colors.ink, width: 2),
      ),
    );
  }
}

/// The low and high alert blocks.
class _ThresholdsCard extends StatelessWidget {
  const _ThresholdsCard({required this.controller, required this.state});

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final reading = state == StrapHrAlertsPageState.reading;
    final failed = state == StrapHrAlertsPageState.readFailed;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp14,
        children: [
          if (reading) ...[
            const _SkeletonBlock(),
            const Padding(
              padding: EdgeInsets.only(top: TdSize.sp12),
              child: _SkeletonBlock(),
            ),
          ] else if (failed) ...[
            const _MissingBlock(),
            const Padding(
              padding: EdgeInsets.only(top: TdSize.sp12),
              child: _MissingBlock(),
            ),
          ] else ...[
            _AlertBlock(
              controller: controller,
              state: state,
              high: true,
              value: controller.highBpm.value,
              enabled: controller.highBpm.value > 0,
              dimmed: offline,
              onToggle: offline ? null : (on) => controller.setHighEnabled(on),
              onStep: offline ? null : controller.stepHigh,
            ),
            _AlertBlock(
              controller: controller,
              state: state,
              high: false,
              topPad: TdSize.sp12,
              value: controller.lowBpm.value,
              enabled: controller.lowBpm.value > 0,
              dimmed: offline,
              onToggle: offline ? null : (on) => controller.setLowEnabled(on),
              onStep: offline ? null : controller.stepLow,
            ),
          ],
        ],
      ),
    );
  }
}

/// One threshold block: its head with a switch, then its stepper.
class _AlertBlock extends StatelessWidget {
  const _AlertBlock({
    required this.controller,
    required this.state,
    required this.high,
    required this.value,
    required this.enabled,
    required this.dimmed,
    required this.onToggle,
    required this.onStep,
    this.topPad = 0,
  });

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;
  final bool high;
  final int value;
  final bool enabled;
  final bool dimmed;
  final ValueChanged<bool>? onToggle;
  final void Function(int direction)? onStep;
  final double topPad;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final bothOff = state == StrapHrAlertsPageState.off;
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Padding(
        padding: EdgeInsets.only(top: topPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Row(
              spacing: TdSize.sp8,
              children: [
                Icon(
                  high ? TdIcons.arrowUp : TdIcons.arrowDown,
                  size: 18,
                  color: colors.acx,
                ),
                Text(
                  high
                      ? StrapHrAlertsCopy.highAlert
                      : StrapHrAlertsCopy.lowAlert,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                const Spacer(),
                TdToggle(value: enabled, onChanged: onToggle),
              ],
            ),
            Row(
              children: [
                Text(
                  high ? StrapHrAlertsCopy.above : StrapHrAlertsCopy.below,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
                const Spacer(),
                _Stepper(
                  value: value,
                  enabled: enabled && onStep != null,
                  dimmed: bothOff,
                  onStep: onStep ?? (_) {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Minus, the value with its unit, plus.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.enabled,
    required this.dimmed,
    required this.onStep,
  });

  final int value;
  final bool enabled;
  final bool dimmed;
  final void Function(int direction) onStep;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp10,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _StepButton(
          icon: TdIcons.minus,
          enabled: enabled,
          onTap: () => onStep(-1),
        ),
        SizedBox(
          width: 78,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              Flexible(
                child: Text(
                  '$value',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: -0.5,
                    color: dimmed ? colors.dim : colors.ink,
                    height: 1,
                  ),
                ),
              ),
              Text(
                StrapHrAlertsCopy.bpm,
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
        _StepButton(
          icon: TdIcons.plus,
          enabled: enabled,
          onTap: () => onStep(1),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Icon(icon, size: 16, color: enabled ? colors.ink : colors.dim),
      ),
    );
  }
}

/// The measuring interval row that opens the interval sheet.
class _MeasuringCard extends StatelessWidget {
  const _MeasuringCard({required this.controller, required this.state});

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final sparse = state == StrapHrAlertsPageState.intervalTooSparse;
    final interval = controller.interval.value;
    final sparsePill = sparse || !interval.alertsOn;
    return Opacity(
      opacity: offline ? 0.45 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: offline ? null : controller.openInterval,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp14,
            horizontal: TdSize.sp18,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Row(
            spacing: TdSize.sp10,
            children: [
              Icon(TdIcons.timer, size: 20, color: colors.acx),
              Text(
                StrapHrAlertsCopy.measuring,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
              const Spacer(),
              TdPill(
                label: StrapHrAlertsCopy.intervalLabel(interval),
                tone: sparsePill ? PillTone.accent : PillTone.well,
              ),
              Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
            ],
          ),
        ),
      ),
    );
  }
}

/// The irregular rhythm switch under the measuring row. While a write runs
/// the switch is dimmed with the loader beside it and taps do nothing.
class _IrregularRhythmCard extends StatelessWidget {
  const _IrregularRhythmCard({required this.controller});

  final StrapHrAlertsController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  Widget _card(BuildContext context) {
    final colors = context.td;
    final row = controller.afRowState;
    final sending = row == AfRowState.sending;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(TdIcons.vibrate, size: 20, color: colors.acx),
            Expanded(
              child: Text(
                StrapHrAlertsCopy.irregularRhythm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            if (sending)
              _Spinning(
                child: Icon(TdIcons.loader, size: 11, color: colors.ink),
              ),
            Opacity(
              opacity: sending ? 0.45 : 1,
              child: TdToggle(
                value: controller.afOn,
                onChanged: sending
                    ? null
                    : (_) => unawaited(controller.toggleAf()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Turns [child] continuously while the framework animations are enabled.
class _Spinning extends StatefulWidget {
  const _Spinning({required this.child});

  final Widget child;

  @override
  State<_Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<_Spinning>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) unawaited(_controller.repeat());
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(turns: _controller, child: widget.child);
  }
}

/// The reading card's placeholder blocks.
class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            _Skeleton(width: 110, height: 18, radius: TdSize.rLg),
            Spacer(),
            _Skeleton(width: 42, height: 26, radius: TdSize.rToggle),
          ],
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            _Skeleton(width: 50, height: 12, radius: TdSize.rPill),
            Spacer(),
            _Skeleton(width: 140, height: 36, radius: TdSize.rButton),
          ],
        ),
      ],
    );
  }
}

/// The read-failed card's outlined missing blocks.
class _MissingBlock extends StatelessWidget {
  const _MissingBlock();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            _Missing(width: 110, height: 18, radius: TdSize.rLg),
            Spacer(),
            _Missing(width: 42, height: 26, radius: TdSize.rToggle),
          ],
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            _Missing(width: 50, height: 12, radius: TdSize.rPill),
            Spacer(),
            _Missing(width: 140, height: 36, radius: TdSize.rButton),
          ],
        ),
      ],
    );
  }
}

/// A filled placeholder bar.
class _Skeleton extends StatelessWidget {
  const _Skeleton({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.dl,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// An outlined missing value.
class _Missing extends StatelessWidget {
  const _Missing({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: context.td.dl),
      ),
    );
  }
}

/// The swept dots the reading state draws.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < 3; index++)
          const TdDot(kind: DotKind.good, size: 14),
        for (var index = 0; index < 4; index++)
          const TdDot(kind: DotKind.pending, size: 14),
      ],
    );
  }
}

/// The scrim and sheet the measuring interval state draws.
class _IntervalSheet extends StatelessWidget {
  const _IntervalSheet({required this.controller});

  final StrapHrAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final selected = controller.interval.value;
    return PopScope(
      canPop: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.closeInterval,
              child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              height: 440,
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp22,
                TdSize.sp12,
                TdSize.sp22,
                TdSize.sp18,
              ),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(TdSize.rCard),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  const Center(child: TdGrabHandle()),
                  Row(
                    children: [
                      Text(
                        StrapHrAlertsCopy.measuringCaption,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwMedium,
                          letterSpacing: TdSize.lsCaps,
                          color: colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: controller.closeInterval,
                        child: Icon(TdIcons.x, size: 18, color: colors.mut),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final option in HrMeasuringInterval.values)
                        _IntervalOption(
                          interval: option,
                          selected: option == selected,
                          onTap: () => controller.pickInterval(option),
                        ),
                    ],
                  ),
                  Row(
                    spacing: TdSize.sp8,
                    children: [
                      Icon(TdIcons.batteryLow, size: 16, color: colors.mut),
                      Expanded(
                        child: Text(
                          StrapHrAlertsCopy.slowerSavesBattery,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsSm,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 15 / TdSize.fsSm,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TdButton(
                    label: StrapHrAlertsCopy.done,
                    onPressed: controller.closeInterval,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One interval row in the sheet: a radio, the label, and what it allows.
class _IntervalOption extends StatelessWidget {
  const _IntervalOption({
    required this.interval,
    required this.selected,
    required this.onTap,
  });

  final HrMeasuringInterval interval;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final on = interval.alertsOn;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? colors.ac : null,
                shape: BoxShape.circle,
                border: selected
                    ? null
                    : Border.all(color: colors.dim, width: 2),
              ),
              child: selected
                  ? Icon(TdIcons.check, size: 13, color: colors.onac)
                  : null,
            ),
            Text(
              StrapHrAlertsCopy.intervalLabel(interval),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
                color: colors.ink,
                height: 20 / TdSize.fsTitleSm,
              ),
            ),
            const Spacer(),
            Text(
              on ? StrapHrAlertsCopy.alertsOn : StrapHrAlertsCopy.noAlerts,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: on ? colors.acx : colors.dim,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
