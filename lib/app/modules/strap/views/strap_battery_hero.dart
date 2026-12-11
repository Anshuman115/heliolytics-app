// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';

/// The dark battery card: strap name, level, battery glyph and link status.
class StrapBatteryHero extends StatelessWidget {
  const StrapBatteryHero({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final level = controller.batteryPercent.value;
    final compact = state == StrapPageState.disconnected;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: compact ? TdSize.sp16 : TdSize.sp20,
        horizontal: compact ? TdSize.sp18 : TdSize.sp22,
      ),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                StrapCopy.strapLabel(
                  controller.strapName.value,
                  controller.strapMac.value,
                ),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwBold,
                  letterSpacing: 1.4,
                  color: colors.mut,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
              Text(
                StrapCopy.battery,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  fontWeight: TdWeight.fwBold,
                  letterSpacing: 1.4,
                  color: colors.mut,
                  height: 11 / TdSize.fsTiny,
                ),
              ),
            ],
          ),
          SizedBox(
            height: compact ? 36 : 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  compact || level == null ? (compact ? StrapCopy.dash : 'Unknown') : '$level',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: compact || level == null
                        ? TdSize.fsNum36
                        : TdSize.fsDisplay,
                    fontWeight: TdWeight.fwBold,
                    color: colors.bg,
                    height: 1,
                  ),
                ),
                if (!compact && level != null) ...[
                  const SizedBox(width: TdSize.sp2),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Text(
                      StrapCopy.percent,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsH3,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 28 / TdSize.fsH3,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                _BatteryGlyph(level: compact ? null : level),
              ],
            ),
          ),
          SizedBox(
            height: 18,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                _StatusDot(state: state),
                Text(
                  StrapCopy.status(
                    state,
                    progress: controller.syncProgressPct,
                  ),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: colors.bg,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const Spacer(),
                Text(
                  StrapCopy.synced(controller.syncedAgo),
                  maxLines: 1,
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
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.state});

  final StrapPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (fill, stroke) = switch (state) {
      StrapPageState.connecting => (null, colors.ac),
      StrapPageState.disconnected => (null, colors.df),
      StrapPageState.readyNeverSynced => (null, colors.bg),
      _ => (colors.ac, null),
    };
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: stroke == null
            ? null
            : Border.all(color: stroke, width: TdSize.rHair),
      ),
    );
  }
}

class _BatteryGlyph extends StatelessWidget {
  const _BatteryGlyph({required this.level});

  /// Null draws the empty outline Pen uses for an unknown level.
  final int? level;

  static const double _innerWidth = 64;
  static const double _innerHeight = 28;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final filled = level == null
        ? 0.0
        : (_innerWidth * level!.clamp(0, 100) / 100).roundToDouble();
    return SizedBox(
      width: 79,
      height: 36,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 72,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TdSize.r9),
              border: Border.all(color: colors.bg, width: TdSize.sp2),
            ),
          ),
          Positioned(
            left: 74,
            top: 14,
            child: Container(
              width: 5,
              height: 8,
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          ),
          if (filled > 0)
            Positioned(
              left: 4,
              top: 4,
              child: Container(
                width: filled,
                height: _innerHeight,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rBar),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
