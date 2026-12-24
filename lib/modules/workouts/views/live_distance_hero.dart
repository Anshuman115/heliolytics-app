// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

/// The Live · distance hero: the frame's caption, the big number and the
/// zone chip. The map view draws a shorter hero with only the pace.
class LiveDistanceHero extends StatelessWidget {
  const LiveDistanceHero({super.key, required this.controller});

  final LiveDistanceController controller;

  static const double _regularHeight = 179;
  static const double _mapHeight = 132;
  static const double _numberHeight = 86;
  static const double _footHeight = 28;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final map = state == LiveDistanceState.mapView;
    final paused = state == LiveDistanceState.paused;
    final autoPaused = state == LiveDistanceState.autoPaused;
    final finding = state == LiveDistanceState.findingGps;
    final approximate = controller.distanceApproximate;
    final caption = switch (state) {
      LiveDistanceState.paused => LiveDistanceCopy.pausedFor,
      LiveDistanceState.autoPaused => LiveDistanceCopy.stillFor,
      LiveDistanceState.findingGps => LiveDistanceCopy.timeCaption,
      LiveDistanceState.gpsWeak => LiveDistanceCopy.paceEstimated,
      LiveDistanceState.locationOff => LiveDistanceCopy.paceFromSteps,
      _ => LiveDistanceCopy.paceNow,
    };
    final value = switch (state) {
      LiveDistanceState.paused => LiveDistanceCopy.clock(controller.pausedSec),
      LiveDistanceState.autoPaused => LiveDistanceCopy.clock(
        controller.stillSec,
      ),
      LiveDistanceState.findingGps => LiveDistanceCopy.clock(
        controller.elapsedSec,
      ),
      _ => LiveDistanceCopy.pace(controller.paceSecPerKm),
    };
    final unit = map || paused || autoPaused || finding
        ? null
        : LiveDistanceCopy.perKm;
    final foot = switch (state) {
      LiveDistanceState.autoPaused =>
        controller.stillSince == null
            ? LiveDistanceCopy.avgSuffix
            : LiveDistanceCopy.lastMovedText(controller.stillSince!),
      LiveDistanceState.findingGps => LiveDistanceCopy.distanceWaitsForGps,
      LiveDistanceState.gpsWeak => LiveDistanceCopy.fromSteps,
      LiveDistanceState.locationOff => LiveDistanceCopy.noMapNoRoute,
      LiveDistanceState.paused => LiveDistanceCopy.keptOut,
      LiveDistanceState.mapView => null,
      _ => LiveDistanceCopy.averagePace(controller.averagePaceSecPerKm),
    };
    final note = _note(state);
    final zoneLabel = paused
        ? LiveDistanceCopy.pausedChipText(
            controller.bpm,
            controller.pauseHrDropBpm,
          )
        : LiveDistanceCopy.zoneChip(controller.liveBpm ?? 0, controller.zone);
    final showZone = paused
        ? controller.bpm != null
        : controller.liveBpm != null;
    return TdCard(
      height: map ? _mapHeight : _regularHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: map
          ? Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp4,
              children: [
                Text(
                  caption,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                _number(colors, value, unit, dim: false),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp4,
              children: [
                SizedBox(
                  height: 29,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        caption,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwMedium,
                          color: colors.mut,
                          letterSpacing: TdSize.lsCaps,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                      if (showZone)
                        TdPill(
                          label: zoneLabel,
                          icon: TdIcons.heart,
                          tone: PillTone.well,
                        ),
                    ],
                  ),
                ),
                _number(colors, value, unit, dim: approximate),
                SizedBox(
                  height: _footHeight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          foot ?? '',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwBold,
                            color: colors.mut,
                            letterSpacing: 1,
                            height: 14 / TdSize.fsCaption,
                          ),
                        ),
                      ),
                      if (note != null)
                        TdHandNote(note, size: TdHandNoteSize.compact),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _number(
    TdColors colors,
    String value,
    String? unit, {
    required bool dim,
  }) => SizedBox(
    height: _numberHeight,
    // A clock past an hour is wider than the card.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp6,
        children: [
        Text(
          value,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsHero,
            fontWeight: TdWeight.fwBold,
            color: dim ? colors.dim : colors.ink,
            letterSpacing: -5,
            height: _numberHeight / TdSize.fsHero,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
        if (unit != null)
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp1),
            child: Text(
              unit,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String? _note(LiveDistanceState state) => switch (state) {
    LiveDistanceState.recording => controller.note,
    LiveDistanceState.paused => LiveDistanceCopy.breathe,
    LiveDistanceState.gpsWeak => LiveDistanceCopy.weakGpsNote,
    LiveDistanceState.findingGps => LiveDistanceCopy.almostThere,
    LiveDistanceState.locationOff => LiveDistanceCopy.phoneCantSeeYou,
    _ => null,
  };
}
