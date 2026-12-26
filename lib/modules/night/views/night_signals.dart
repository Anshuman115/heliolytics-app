// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The night's three tiles: time in bed, wakes and naps.
class NightSignals extends StatelessWidget {
  const NightSignals({
    super.key,
    required this.controller,
    this.missing = false,
    this.napsText,
    this.tone = SignalTone.normal,
  });

  final NightController controller;

  /// Draws every value as an em dash on a night the strap was not worn.
  final bool missing;

  /// Replaces the naps value, e.g. `None` on a deleted night.
  final String? napsText;

  /// The tiles' edge, e.g. the dashed edge of a deleted night.
  final SignalTone tone;

  /// The narrowest tile that still holds `10h 00m` at the normal text size.
  static const double _minTile = 90;

  @override
  Widget build(BuildContext context) {
    final dash = NightCopy.dash;
    final naps = controller.naps;
    final wakes = controller.wakeEvents;
    final inBed = controller.inBedMins;
    final tiles = [
      _Tile(
        label: NightCopy.inBed,
        tone: tone,
        value: missing || inBed == null ? dash : NightCopy.duration(inBed),
        pending: !missing && controller.detailsPending.value,
      ),
      _Tile(
        label: NightCopy.wakes,
        tone: tone,
        value: missing || wakes == null ? dash : NightCopy.count(wakes),
      ),
      _Tile(
        label: NightCopy.naps,
        tone: tone,
        value:
            napsText ??
            (missing
                ? dash
                : (naps > 0 ? NightCopy.count(naps) : NightCopy.none)),
      ),
    ];
    final tileWidth =
        (nightPageWidth(context) - TdSize.sp8 * (tiles.length - 1)) /
        tiles.length;
    if (tileWidth < _minTile * nightTextScale(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: tiles,
      );
    }
    return Row(
      spacing: TdSize.sp8,
      children: [for (final tile in tiles) Expanded(child: tile)],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.tone,
    required this.value,
    this.pending = false,
  });

  final String label;
  final SignalTone tone;
  final String value;

  /// Draws a still bar in the value's place while its read is out.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final missing = value == NightCopy.dash || tone == SignalTone.missing;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: pending
          ? label
          : NightCopy.spoken(label, missing ? NightCopy.notRecorded : value),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          TdSignal(label: label, tone: tone, value: pending ? ' ' : value),
          Positioned(
            left: TdSize.sp10,
            bottom: TdSize.sp12,
            child: NightPending(
              pending: pending,
              width: 60,
              height: 16,
              tone: SkeletonTone.card,
              child: const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
