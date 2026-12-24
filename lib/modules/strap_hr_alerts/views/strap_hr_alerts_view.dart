// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';
import 'package:heliolytics/modules/strap_hr_alerts/views/strap_hr_alerts_copy.dart';

/// Strap › Heart-rate alerts: the band the strap buzzes outside, the low and
/// high thresholds, and the measuring interval they need.
class StrapHrAlertsView extends GetView<StrapHrAlertsController> {
  const StrapHrAlertsView({super.key});

  static const Set<StrapHrAlertsPageState> _offTone = {
    StrapHrAlertsPageState.saveFailed,
    StrapHrAlertsPageState.intervalTooSparse,
    StrapHrAlertsPageState.readFailed,
    StrapHrAlertsPageState.strapOffline,
    StrapHrAlertsPageState.notConfirmed,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final sheet = controller.intervalSheetOpen.value;
      final unread =
          state == StrapHrAlertsPageState.reading ||
          state == StrapHrAlertsPageState.readFailed;
      // Every other state has a read behind it.
      final read = controller.held.value ?? const HrStrapSettings();
      final notHeld = controller.unconfirmed.value;
      final stressNotHeld = controller.stressUnconfirmed.value;
      final failure = switch (state) {
        StrapHrAlertsPageState.saveFailed =>
          controller.saveError.value ?? StrapHrAlertsCopy.saveFailedToast,
        StrapHrAlertsPageState.notConfirmed => StrapHrAlertsCopy.notConfirmed(
          notHeld!,
        ),
        StrapHrAlertsPageState.saved => null,
        _ when stressNotHeld != null => StrapHrAlertsCopy.notConfirmed(
          stressNotHeld,
        ),
        _ when controller.stressFailed.value =>
          controller.stressError.value ?? StrapHrAlertsCopy.saveFailedToast,
        _ when controller.afFailed.value => StrapHrAlertsCopy.saveFailedToast,
        _ => null,
      };
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      return Material(
        type: MaterialType.transparency,
        child: DayTone(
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
                        subtitle:
                            controller.readError.value ??
                            StrapHrAlertsCopy.didNotAnswer,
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
                    if (unread || read.hasAlerts) ...[
                      _Hero(controller: controller, state: state),
                      if (unread || controller.band != null)
                        _BandCard(controller: controller, state: state),
                      _ThresholdsCard(controller: controller, state: state),
                    ],
                    if (!unread) ...[
                      if (read.interval != null)
                        _MeasuringCard(controller: controller, state: state),
                      _IrregularRhythmCard(controller: controller),
                      if (read.stressBuzz != null)
                        _HighStressCard(controller: controller, state: state),
                    ],
                    const Spacer(),
                    if (state == StrapHrAlertsPageState.reading) ...[
                      const _LoadingDots(),
                      const SizedBox(height: TdSize.sp12),
                      const _FinePrint(StrapHrAlertsCopy.readingStrap),
                      _actions(state),
                    ] else if (state == StrapHrAlertsPageState.readFailed) ...[
                      if (controller.strapConnected)
                        const Center(
                          child: TdHandNote(
                            StrapHrAlertsCopy.noAnswer,
                            size: TdHandNoteSize.h2,
                          ),
                        ),
                      _actions(state),
                    ] else ...[
                      if (read.hasAlerts) _finePrint(state),
                      if (read.hasAlerts || read.interval != null)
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
                  child: TdTap(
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
              if (failure != null)
                Positioned(
                  left: TdSize.sp16 + TdSize.sp20,
                  right: TdSize.sp16 + TdSize.sp20,
                  bottom: 78,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 46),
                    child: TdToast(
                      icon: TdIcons.triangleAlert,
                      label: failure,
                      size: TdToastSize.card,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _finePrint(StrapHrAlertsPageState state) {
    final text = switch (state) {
      StrapHrAlertsPageState.intervalTooSparse when controller.measuring > 0 =>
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
    if (state == StrapHrAlertsPageState.saveFailed ||
        state == StrapHrAlertsPageState.notConfirmed) {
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
    final low = controller.low;
    final high = controller.high;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final off = !reading && !failed && low == 0 && high == 0;
    final paused =
        !reading && !failed && !offline && !off && !controller.alertsCanBuzz;
    final muted = off || paused || offline;
    final value = low == 0
        ? '$high'
        : high == 0
        ? '$low'
        : StrapHrAlertsCopy.band(low, high);
    final (
      String hero,
      String chip,
      IconData chipIcon,
      PillTone chipTone,
    ) = switch (state) {
      StrapHrAlertsPageState.readFailed => (
        '',
        StrapHrAlertsCopy.notReadChip,
        TdIcons.heartPulse,
        PillTone.well,
      ),
      StrapHrAlertsPageState.strapOffline => (
        off ? StrapHrAlertsCopy.offHero : value,
        StrapHrAlertsCopy.lastRead,
        TdIcons.heartPulse,
        PillTone.well,
      ),
      _ when off => (
        StrapHrAlertsCopy.offHero,
        StrapHrAlertsCopy.noHeartAlerts,
        TdIcons.heartOff,
        PillTone.well,
      ),
      _ when paused => (
        StrapHrAlertsCopy.pausedHero,
        StrapHrAlertsCopy.noBuzz,
        TdIcons.heartOff,
        PillTone.well,
      ),
      _ => (
        value,
        low == 0
            ? StrapHrAlertsCopy.buzzAbove
            : high == 0
            ? StrapHrAlertsCopy.buzzBelow
            : StrapHrAlertsCopy.buzzOutsideBand,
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
            child: TdSkeleton(
              width: 230,
              height: 56,
              radius: TdSize.rTile,
              tone: SkeletonTone.dl,
            ),
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: TdSkeleton(
              width: 130,
              height: 24,
              radius: TdSize.rPill,
              tone: SkeletonTone.dl,
            ),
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
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp8,
                children: [
                  Text(
                    hero,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: heroSize,
                      fontWeight: TdWeight.fwBold,
                      letterSpacing: -2.5,
                      color: muted ? colors.dim : colors.ink,
                      height: 1,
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
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 29),
            child: Align(
              alignment: Alignment.centerLeft,
              heightFactor: 1,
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
    final low = controller.low;
    final high = controller.high;
    final hasBand =
        state != StrapHrAlertsPageState.intervalTooSparse &&
        !reading &&
        !failed &&
        low > 0 &&
        high > 0;
    final (min, max) = controller.band ?? (0, 0);
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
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
            const TdSkeleton(
              width: 288,
              height: 18,
              radius: TdSize.rPill,
              tone: SkeletonTone.dl,
            )
          else if (failed)
            const _Missing(width: 288, height: 18, radius: TdSize.rPill)
          else
            _BandTrack(
              min: min,
              max: max,
              low: low,
              high: high,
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
    final reading = state == StrapHrAlertsPageState.reading;
    final failed = state == StrapHrAlertsPageState.readFailed;
    final offline = state == StrapHrAlertsPageState.strapOffline;
    final read = controller.held.value ?? const HrStrapSettings();
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp16,
        TdSize.sp20,
        TdSize.sp16,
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
            if (read.high != null)
              _AlertBlock(
                state: state,
                high: true,
                value: controller.high,
                canStep: read.highChoices.isNotEmpty,
                dimmed: offline,
                onToggle:
                    offline || controller.high == 0 && read.highChoices.isEmpty
                    ? null
                    : controller.setHighEnabled,
                onStep: offline ? null : controller.stepHigh,
              ),
            if (read.low != null)
              _AlertBlock(
                state: state,
                high: false,
                topPad: read.high == null ? 0 : TdSize.sp12,
                value: controller.low,
                canStep: read.lowChoices.isNotEmpty,
                dimmed: offline,
                onToggle:
                    offline || controller.low == 0 && read.lowChoices.isEmpty
                    ? null
                    : controller.setLowEnabled,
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
    required this.state,
    required this.high,
    required this.value,
    required this.canStep,
    required this.dimmed,
    required this.onToggle,
    required this.onStep,
    this.topPad = 0,
  });

  final StrapHrAlertsPageState state;
  final bool high;
  final int value;
  final bool canStep;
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
                TdToggle(
                  label: high
                      ? StrapHrAlertsCopy.highAlert
                      : StrapHrAlertsCopy.lowAlert,
                  value: value > 0,
                  onChanged: onToggle,
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: TdSize.sp8,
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
                _Stepper(
                  value: value,
                  enabled: value > 0 && canStep && onStep != null,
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
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp10,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        TdStepper(
          icon: TdIcons.minus,
          onTap: enabled ? () => onStep(-1) : null,
          size: 36,
          iconSize: 16,
          radius: TdSize.rButton,
        ),
        SizedBox(
          width: 78,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp3,
              children: [
                Text(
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
        ),
        TdStepper(
          icon: TdIcons.plus,
          onTap: enabled ? () => onStep(1) : null,
          size: 36,
          iconSize: 16,
          radius: TdSize.rButton,
        ),
      ],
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
    final interval = controller.measuring;
    final sparsePill = !controller.alertsCanBuzz;
    return Opacity(
      opacity: offline ? 0.45 : 1,
      child: TdTap(
        onTap: offline ? null : controller.openInterval,
        child: TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp14,
            horizontal: TdSize.sp18,
          ),
          child: Row(
            spacing: TdSize.sp10,
            children: [
              Icon(TdIcons.timer, size: 20, color: colors.acx),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp10,
                  runSpacing: TdSize.sp6,
                  children: [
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
                    TdPill(
                      label: StrapHrAlertsCopy.intervalLabel(interval),
                      tone: sparsePill ? PillTone.accent : PillTone.well,
                    ),
                  ],
                ),
              ),
              Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
            ],
          ),
        ),
      ),
    );
  }
}

/// The irregular rhythm switch under the measuring row.
class _IrregularRhythmCard extends StatelessWidget {
  const _IrregularRhythmCard({required this.controller});

  final StrapHrAlertsController controller;

  @override
  Widget build(BuildContext context) => Obx(
    () => _SwitchCard(
      label: StrapHrAlertsCopy.irregularRhythm,
      value: controller.afOn,
      sending: controller.afRowState == AfRowState.sending,
      onToggle: () => unawaited(controller.toggleAf()),
    ),
  );
}

/// The high stress buzz switch; drawn when the strap reports it.
class _HighStressCard extends StatelessWidget {
  const _HighStressCard({required this.controller, required this.state});

  final StrapHrAlertsController controller;
  final StrapHrAlertsPageState state;

  @override
  Widget build(BuildContext context) {
    final offline = state == StrapHrAlertsPageState.strapOffline;
    return Obx(
      () => Opacity(
        opacity: offline ? 0.45 : 1,
        child: _SwitchCard(
          label: StrapHrAlertsCopy.highStress,
          value: controller.held.value?.stressBuzz ?? false,
          sending: controller.stressSending.value,
          onToggle: offline ? null : () => unawaited(controller.toggleStress()),
        ),
      ),
    );
  }
}

/// A switch that writes at once. While a write runs the switch is dimmed with
/// the loader beside it and taps do nothing.
class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.label,
    required this.value,
    required this.sending,
    required this.onToggle,
  });

  final String label;
  final bool value;
  final bool sending;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp20,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(TdIcons.vibrate, size: 20, color: colors.acx),
            Expanded(
              child: Text(
                label,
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
              TdSpinning(
                child: Icon(TdIcons.loader, size: 11, color: colors.ink),
              ),
            Opacity(
              opacity: sending ? 0.45 : 1,
              child: TdToggle(
                label: label,
                value: value,
                onChanged: sending || onToggle == null
                    ? null
                    : (_) => onToggle!(),
              ),
            ),
          ],
        ),
      ),
    );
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
            TdSkeleton(
              width: 110,
              height: 18,
              radius: TdSize.rLg,
              tone: SkeletonTone.dl,
            ),
            Spacer(),
            TdSkeleton(
              width: 42,
              height: 26,
              radius: TdSize.rToggle,
              tone: SkeletonTone.dl,
            ),
          ],
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            TdSkeleton(
              width: 50,
              height: 12,
              radius: TdSize.rPill,
              tone: SkeletonTone.dl,
            ),
            Spacer(),
            TdSkeleton(
              width: 140,
              height: 36,
              radius: TdSize.rButton,
              tone: SkeletonTone.dl,
            ),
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
    // Continuous first, then by minutes; automatic (0xff) sorts last.
    final choices = [...?controller.held.value?.intervalChoices]
      ..sort(
        (a, b) => a == strapHrIntervalContinuous
            ? -1
            : b == strapHrIntervalContinuous
            ? 1
            : a.compareTo(b),
      );
    return PopScope(
      canPop: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: controller.closeInterval,
              child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(
                minHeight: 440,
                maxHeight: max(440, MediaQuery.sizeOf(context).height * 0.9),
              ),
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
                mainAxisSize: MainAxisSize.min,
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
                      TdTap(
                        label: StrapHrAlertsCopy.close,
                        onTap: controller.closeInterval,
                        child: Icon(TdIcons.x, size: 18, color: colors.mut),
                      ),
                    ],
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final option in choices)
                            _IntervalOption(
                              interval: option,
                              selected: option == selected,
                              onTap: () => controller.pickInterval(option),
                            ),
                        ],
                      ),
                    ),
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

  final int interval;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final on = StrapHealthSettingsService.allowsHrAlerts(interval);
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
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
            Expanded(
              child: Text(
                StrapHrAlertsCopy.intervalLabel(interval),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
                  color: colors.ink,
                  height: 20 / TdSize.fsTitleSm,
                ),
              ),
            ),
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
