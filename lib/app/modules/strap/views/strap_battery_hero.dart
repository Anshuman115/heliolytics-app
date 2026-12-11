// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';

/// How tall Pen draws the card: the full number, a shorter one under a
/// banner, the dash of a lost link, or the word for a level never read.
enum _HeroShape { full, compact, dense, unknown }

/// The dark battery card: strap name, level, battery glyph and link status.
class StrapBatteryHero extends StatelessWidget {
  const StrapBatteryHero({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final level = controller.batteryPercent.value;
    final shape = switch (state) {
      StrapPageState.disconnected ||
      StrapPageState.statusUnavailable => _HeroShape.dense,
      StrapPageState.batteryUnknown => _HeroShape.unknown,
      StrapPageState.syncError ||
      StrapPageState.keyRequired => _HeroShape.compact,
      _ => _HeroShape.full,
    };
    final snug = shape == _HeroShape.dense || shape == _HeroShape.compact;
    final syncing = state == StrapPageState.syncing;
    final numberSize = switch (shape) {
      _HeroShape.full => TdSize.fsDisplay,
      _HeroShape.compact => TdSize.fsNum76,
      _HeroShape.dense || _HeroShape.unknown => TdSize.fsNum36,
    };
    final numberRow = switch (shape) {
      _HeroShape.full => 86.0,
      _HeroShape.compact => 76.0,
      _HeroShape.dense || _HeroShape.unknown => 36.0,
    };
    final unknown = shape == _HeroShape.dense || shape == _HeroShape.unknown;
    final levelText = switch (shape) {
      _HeroShape.dense => StrapCopy.dash,
      _HeroShape.unknown => StrapCopy.unknownLevel,
      _ => level?.toString() ?? StrapCopy.unknownLevel,
    };
    final pct = controller.syncProgressPct;
    final eta = StrapCopy.eta(controller.syncEstimateMinutes);
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: snug ? TdSize.sp16 : TdSize.sp20,
        horizontal: snug ? TdSize.sp18 : TdSize.sp22,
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
              _Caps(
                StrapCopy.strapLabel(
                  controller.strapName.value,
                  controller.strapMac.value,
                ),
              ),
              const _Caps(StrapCopy.battery),
            ],
          ),
          SizedBox(
            height: numberRow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  levelText,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: numberSize,
                    fontWeight: TdWeight.fwBold,
                    color: colors.bg,
                    height: 1,
                  ),
                ),
                if (!unknown && level != null) ...[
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
                _BatteryGlyph(level: unknown ? null : level),
              ],
            ),
          ),
          SizedBox(
            height: 18,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                _StatusDot(state: state),
                Flexible(
                  child: Text(
                    StrapCopy.status(state, progress: pct),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwBold,
                      color: colors.bg,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  StrapCopy.syncLine(state, controller.syncedAgo),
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
          if (state == StrapPageState.syncError)
            SizedBox(
              height: 14,
              child: Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.triangleAlert, size: 13, color: colors.acx),
                  Expanded(
                    child: Text(
                      StrapCopy.syncFailedNote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (syncing) ...[
            SizedBox(
              height: 8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(TdSize.rXs),
                child: ColoredBox(
                  color: colors.well,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: pct.clamp(0, 100) / 100,
                    child: ColoredBox(color: colors.ac),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 13,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Micro(StrapCopy.pulled(pct)),
                  if (eta != null) _Micro(eta),
                ],
              ),
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: TdPill(
                label: StrapCopy.syncDetailsEntry,
                tone: PillTone.well,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Caps extends StatelessWidget {
  const _Caps(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsTiny,
        fontWeight: TdWeight.fwBold,
        letterSpacing: 1.4,
        color: colors.mut,
        height: 11 / TdSize.fsTiny,
      ),
    );
  }
}

class _Micro extends StatelessWidget {
  const _Micro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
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

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.state});

  final StrapPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (fill, stroke) = switch (state) {
      StrapPageState.connecting => (null, colors.ac),
      StrapPageState.disconnected ||
      StrapPageState.statusUnavailable => (null, colors.df),
      StrapPageState.readyNeverSynced => (null, colors.bg),
      StrapPageState.syncError ||
      StrapPageState.keyRequired => (colors.acx, null),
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
    final current = level;
    final filled = current == null
        ? 0.0
        : (_innerWidth * current.clamp(0, 100) / 100).roundToDouble();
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
