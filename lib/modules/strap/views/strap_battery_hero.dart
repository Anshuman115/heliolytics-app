// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// How tall OpenPencil draws the card: the full number, a shorter one under a
/// banner, the dash of a lost link, or the word for a level never read.
enum _HeroShape { full, compact, dense, unknown }

/// How long the level and the sync bar take to reach a new reading.
const Duration _progressTime = Duration(milliseconds: 180);

/// The dark battery card: strap name, level, battery glyph and link status.
/// Its quiet text is `dim`: `mut` is too close to `ink`.
class StrapBatteryHero extends StatelessWidget {
  const StrapBatteryHero({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final level = controller.batteryPercent.value;
    final drawn = switch (state) {
      StrapPageState.disconnected ||
      StrapPageState.bluetoothOff ||
      StrapPageState.permissionMissing ||
      StrapPageState.statusUnavailable => _HeroShape.dense,
      StrapPageState.batteryUnknown => _HeroShape.unknown,
      StrapPageState.syncError ||
      StrapPageState.keyRequired ||
      StrapPageState.preparing ||
      StrapPageState.linkDropped ||
      StrapPageState.uploadWaiting ||
      StrapPageState.signedOut ||
      StrapPageState.syncInterrupted ||
      StrapPageState.syncFailed ||
      StrapPageState.settingsFailed ||
      StrapPageState.strapBusy => _HeroShape.compact,
      _ when controller.kindsHero => _HeroShape.compact,
      _ => _HeroShape.full,
    };
    // No level to draw, as on the first frame before the saved one is read,
    // is the word OpenPencil draws small: at the 86 or 76 px of a number it
    // is wider than the card.
    final shape =
        level == null &&
            (drawn == _HeroShape.full || drawn == _HeroShape.compact)
        ? _HeroShape.unknown
        : drawn;
    final snug = shape == _HeroShape.dense || shape == _HeroShape.compact;
    final kindsHero = controller.kindsHero;
    final kinds = controller.kinds;
    final syncing = state == StrapPageState.syncing && !kindsHero;
    final heroNote = StrapCopy.heroNote(state);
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
    // The note of an interrupted sync already says the level is an old one.
    final lastRead =
        !unknown &&
        !controller.linked &&
        heroNote != StrapCopy.lastBatteryReading;
    return TdCard(
      padding: EdgeInsets.symmetric(
        vertical: snug ? TdSize.sp16 : TdSize.sp20,
        horizontal: snug ? TdSize.sp18 : TdSize.sp22,
      ),
      color: colors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp4,
            children: [
              _Caps(
                StrapCopy.strapLabel(
                  controller.strapName.value,
                  controller.strapMac.value,
                ),
              ),
              _Caps(lastRead ? StrapCopy.batteryLastRead : StrapCopy.battery),
            ],
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: numberRow),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    heightFactor: 1,
                    // An enlarged number takes the width beside the glyph and
                    // no more.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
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
                                  color: colors.dim,
                                  height: 28 / TdSize.fsH3,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                _BatteryGlyph(level: unknown ? null : level),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp6,
            children: [
              // Level with the first line of the status, however large.
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(18),
                child: Center(child: _StatusDot(state: state)),
              ),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp6,
                  runSpacing: TdSize.sp2,
                  children: [
                    Text(
                      StrapCopy.status(
                        state,
                        progress: pct,
                        kind: controller.syncKind ?? kinds.current,
                        kinds: kindsHero,
                        uploading: controller.uploading,
                        keyRejected: controller.keyRejected,
                        pendingUpload: controller.hasPendingUpload,
                      ),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwBold,
                        color: colors.bg,
                        height: 18 / TdSize.fsBody,
                      ),
                    ),
                    // Its own Obx: the age reads the clock, which moves each
                    // minute without any other part of the page changing.
                    Obx(
                      () => Text(
                        _rightText(
                          state,
                          kindsHero,
                          kinds,
                          controller.syncedAgo,
                        ),
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.dim,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (kindsHero) ...[
            _KindDots(kinds: kinds),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    StrapCopy.kindsCount(kinds),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.dim,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                  TdTap(
                    onTap: () => Get.toNamed<void>(Routes.syncKinds),
                    child: Row(
                      spacing: TdSize.sp2,
                      children: [
                        Text(
                          StrapCopy.details,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwBold,
                            color: colors.bg,
                            height: 14 / TdSize.fsCaption,
                          ),
                        ),
                        Icon(TdIcons.chevronRight, size: 12, color: colors.bg),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (heroNote != null)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 14),
              child: Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.triangleAlert, size: 13, color: colors.acx),
                  Expanded(
                    child: Text(
                      heroNote,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.dim,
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
                  // One bar for each run: a new run starts at its own value.
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(controller.runStartedAt),
                    tween: Tween(end: pct.clamp(0, 100) / 100),
                    duration: tdMotion(context, _progressTime),
                    curve: Curves.easeOut,
                    builder: (context, shown, fill) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: shown,
                      child: fill,
                    ),
                    child: ColoredBox(color: colors.ac),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Micro(StrapCopy.pulled(pct)),
                if (eta != null) _Micro(eta),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TdPill(
                label: StrapCopy.syncDetailsEntry,
                tone: PillTone.well,
                onTap: () => Get.toNamed<void>(Routes.syncKinds),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The right side of the status row: the time of the last sync, or the count
/// of a run that just ended.
String _rightText(
  StrapPageState state,
  bool kindsHero,
  SyncKindsSnapshot kinds,
  Duration? syncedAgo,
) => switch (state) {
  StrapPageState.uploadComplete when kindsHero => StrapCopy.kindsTotal(kinds),
  _ => StrapCopy.syncLine(state, syncedAgo),
};

/// Ten dots, the leading ones filled for the kinds reached so far, the next
/// one ringed while a kind is being read.
class _KindDots extends StatelessWidget {
  const _KindDots({required this.kinds});

  final SyncKindsSnapshot kinds;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final filled = kinds.dots;
    final ringed = kinds.pullingDot;
    return SizedBox(
      height: 12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < syncDotCount; index++)
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: index < filled ? colors.ac : null,
                border: index < filled
                    ? null
                    : Border.all(
                        color: index == ringed ? colors.bg : colors.dim,
                        width: index == ringed ? TdSize.sp2 : TdSize.rHair,
                      ),
              ),
            ),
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
        color: colors.dim,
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
        color: colors.dim,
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
      StrapPageState.bluetoothOff ||
      StrapPageState.permissionMissing ||
      StrapPageState.statusUnavailable => (null, colors.dim),
      StrapPageState.readyNeverSynced => (null, colors.bg),
      StrapPageState.syncError ||
      StrapPageState.keyRequired ||
      StrapPageState.signedOut ||
      StrapPageState.linkDropped ||
      StrapPageState.syncInterrupted ||
      StrapPageState.syncFailed ||
      StrapPageState.settingsFailed ||
      StrapPageState.strapBusy => (colors.acx, null),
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

  /// Null draws the empty outline OpenPencil uses for an unknown level.
  final int? level;

  static const double _innerWidth = 64;
  static const double _innerHeight = 28;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final current = level;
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
          if (current != null)
            Positioned(
              left: 4,
              top: 4,
              // Built once a level is known, so the first one is drawn at rest.
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: current.clamp(0, 100).toDouble()),
                duration: tdMotion(context, _progressTime),
                curve: Curves.easeOut,
                builder: (context, shown, _) => Container(
                  width: (_innerWidth * shown / 100).roundToDouble(),
                  height: _innerHeight,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rBar),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
