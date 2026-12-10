// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';
import 'package:heliolytics/app/modules/body/views/body_hr_chart.dart';

/// The heart-rate hero: the latest, live or resting number, its state chip and
/// caption, and the live trace or waiting row under it.
class BodyHrHero extends StatelessWidget {
  const BodyHrHero({super.key, required this.controller});

  final BodyController controller;

  static const double _numberBoxHeight = 83;
  static const double _numberLine = 83;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final live = controller.live.value;
    final accentStatus = state == BodyPageState.live;
    final note = _note(state, controller);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                BodyCopy.heartRate,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              _Chip(controller: controller, state: state),
            ],
          ),
          SizedBox(
            height: _numberBoxHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp6,
              children: [
                Text(
                  controller.hrBpm?.toString() ?? '\u2014',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum92,
                    fontWeight: TdWeight.fwBold,
                    color: controller.hrBpm == null ? colors.dim : colors.ink,
                    letterSpacing: -3,
                    height: _numberLine / TdSize.fsNum92,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                Text(
                  BodyCopy.bpm,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp6,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: accentStatus ? colors.ac : colors.acx,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        _statusLabel(state, controller),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwBold,
                          color: accentStatus ? colors.ac : colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (note != null) ...[
                const SizedBox(width: TdSize.sp6),
                Flexible(
                  child: TdHandNote(note, size: TdHandNoteSize.compact),
                ),
              ],
            ],
          ),
          if (state == BodyPageState.live)
            BodyHrChart(
              values: [for (final sample in live.recentSamples) sample.bpm],
              height: 52,
              accent: true,
            ),
          if (state == BodyPageState.connecting) const _Waiting(),
        ],
      ),
    );
  }

  static String _statusLabel(BodyPageState state, BodyController controller) {
    return switch (state) {
      BodyPageState.live => 'LIVE \u00b7 NOW',
      BodyPageState.resting => 'RESTING',
      BodyPageState.noData => 'NO DATA',
      _ => switch (controller.latestAt) {
        final at? => 'LATEST \u00b7 ${formatChartTime(at)}',
        null => 'LATEST',
      },
    };
  }

  static String? _note(BodyPageState state, BodyController controller) {
    return switch (state) {
      BodyPageState.outOfRange => controller.note,
      BodyPageState.latest ||
      BodyPageState.hrDetail ||
      BodyPageState.noSecondBySecondData ||
      BodyPageState.noSpotReadings ||
      BodyPageState.spotReadings ||
      BodyPageState.startFailed ||
      BodyPageState.strapLost => BodyCopy.noteSteady,
      BodyPageState.live => BodyCopy.noteNow,
      BodyPageState.connecting => BodyCopy.noteOneSec,
      BodyPageState.resting => BodyCopy.noteResting,
      BodyPageState.noData => BodyCopy.noteNoBeats,
      BodyPageState.baseline => BodyCopy.noteLearningYou,
      BodyPageState.spo2Missing => BodyCopy.noteNoSpo2,
      BodyPageState.emptyDay ||
      BodyPageState.loading ||
      BodyPageState.error => null,
    };
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.controller, required this.state});

  final BodyController controller;
  final BodyPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (label, icon, fill, foreground, fillColor) = switch (state) {
      BodyPageState.live => (
        BodyCopy.live,
        TdIcons.heart,
        colors.ac,
        colors.onac,
        null,
      ),
      BodyPageState.connecting => (
        BodyCopy.connecting,
        TdIcons.loader,
        colors.well,
        colors.ink,
        colors.acx,
      ),
      _ => (
        BodyCopy.startLive,
        TdIcons.heart,
        colors.well,
        colors.ink,
        colors.ink,
      ),
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: state == BodyPageState.live || state == BodyPageState.connecting
          ? null
          : controller.startLive,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp5,
          children: [
            Icon(icon, size: 14, color: fillColor ?? foreground),
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: foreground,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(
          color: colors.df,
          width: TdSize.rHair,
          strokeAlign: BorderSide.strokeAlignInside,
        ),
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp3,
        children: [
          Icon(TdIcons.radio, size: 16, color: colors.dim),
          Text(
            BodyCopy.waiting,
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
    );
  }
}
