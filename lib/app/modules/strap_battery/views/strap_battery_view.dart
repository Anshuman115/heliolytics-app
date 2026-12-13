// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/battery_history.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap_battery/controllers/strap_battery_controller.dart';
import 'package:heliolytics/app/modules/strap_battery/views/strap_battery_copy.dart';

/// Strap › Battery: the level hero, the charging and drain cards, the
/// 14-day history dots and the low-battery reminder.
class StrapBatteryView extends GetView<StrapBatteryController> {
  const StrapBatteryView({super.key});

  static const Set<StrapBatteryPageState> _offTone = {
    StrapBatteryPageState.critical5,
    StrapBatteryPageState.low15,
    StrapBatteryPageState.drainingFast,
    StrapBatteryPageState.historyFailed,
    StrapBatteryPageState.offline,
    StrapBatteryPageState.strapAway,
    StrapBatteryPageState.unknown,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final note = controller.footerNote;
      return DayTone(
        state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              const StrapHeader(title: StrapBatteryCopy.title),
              if (_banner(state) != null &&
                  !(state == StrapBatteryPageState.critical5 &&
                      controller.bannerDismissed.value))
                _banner(state)!,
              _Hero(controller: controller, state: state),
              if (state == StrapBatteryPageState.charging)
                _ChargingCard(controller: controller),
              if (state == StrapBatteryPageState.drainingFast)
                _DrainCard(controller: controller),
              _HistoryCard(controller: controller, state: state),
              if (state == StrapBatteryPageState.loading)
                _SignalsSkeleton()
              else if (_showSignals(state))
                _Signals(controller: controller, state: state),
              if (state == StrapBatteryPageState.historyFailed)
                TdButton(
                  label: StrapBatteryCopy.retry,
                  icon: TdIcons.refreshCw,
                  kind: ButtonKind.secondary,
                  onPressed: controller.retryHistory,
                ),
              if (_showReminder(state)) _Reminder(controller: controller),
              const Spacer(),
              if (note != BatteryFooterNote.none)
                Center(
                  child: TdHandNote(
                    StrapBatteryCopy.footer(note),
                    size: TdHandNoteSize.h2,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  bool _showSignals(StrapBatteryPageState state) =>
      state == StrapBatteryPageState.loaded ||
      state == StrapBatteryPageState.offline ||
      state == StrapBatteryPageState.unknown ||
      state == StrapBatteryPageState.critical5 ||
      state == StrapBatteryPageState.low15;

  bool _showReminder(StrapBatteryPageState state) =>
      state == StrapBatteryPageState.loaded ||
      state == StrapBatteryPageState.charging ||
      state == StrapBatteryPageState.strapAway ||
      state == StrapBatteryPageState.unknown ||
      state == StrapBatteryPageState.critical5 ||
      state == StrapBatteryPageState.low15;

  Widget? _banner(StrapBatteryPageState state) => switch (state) {
    StrapBatteryPageState.offline => TdBanner(
      icon: TdIcons.wifiOff,
      title: StrapBatteryCopy.offlineTitle,
      subtitle: StrapBatteryCopy.showingSavedCopy,
      actionLabel: StrapBatteryCopy.retry,
      onAction: controller.retryHistory,
    ),
    StrapBatteryPageState.historyFailed => TdBanner(
      icon: TdIcons.cloudOff,
      title: StrapBatteryCopy.historyFailedTitle,
      subtitle: StrapBatteryCopy.cloudDidNotAnswer,
      actionLabel: StrapBatteryCopy.retry,
      onAction: controller.retryHistory,
    ),
    StrapBatteryPageState.strapAway => TdBanner(
      icon: TdIcons.bluetoothOff,
      title: StrapBatteryCopy.strapNotConnected,
      subtitle: StrapBatteryCopy.outOfRangeLine(controller.shownLevel),
      actionLabel: StrapBatteryCopy.scan,
      onAction: controller.scanStrap,
    ),
    StrapBatteryPageState.unknown => TdBanner(
      icon: TdIcons.battery,
      title: StrapBatteryCopy.batteryUnknownTitle,
      subtitle: StrapBatteryCopy.strapNotReadYet,
      actionLabel: StrapBatteryCopy.read,
      onAction: controller.readStrap,
    ),
    StrapBatteryPageState.critical5 => TdBanner(
      icon: TdIcons.batteryWarning,
      title: StrapBatteryCopy.criticalTitle,
      subtitle: StrapBatteryCopy.stopsAt3,
      actionLabel: StrapBatteryCopy.dismiss,
      onAction: controller.dismissBanner,
    ),
    StrapBatteryPageState.low15 => TdBanner(
      icon: TdIcons.batteryLow,
      title: StrapBatteryCopy.batteryLowTitle,
      subtitle:
          StrapBatteryCopy.daysLeftChip(
            controller.shownLevel,
            controller.drainPerDay,
          ) ??
          '',
      actionLabel: StrapBatteryCopy.snooze,
      onAction: controller.snoozeReminder,
    ),
    StrapBatteryPageState.drainingFast => TdBanner(
      icon: TdIcons.trendingDown,
      title: StrapBatteryCopy.drainingFastTitle,
      subtitle: StrapBatteryCopy.drainLine(
        controller.nowDrain,
        controller.usualDrain,
      ),
    ),
    _ => null,
  };
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapBatteryController controller;
  final StrapBatteryPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final level = controller.shownLevel;
    final loading = state == StrapBatteryPageState.loading;
    final unknown = state == StrapBatteryPageState.unknown;
    final away = state == StrapBatteryPageState.strapAway;
    final chip = _chip();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Caps(
                controller.heroLabel.isEmpty
                    ? StrapBatteryCopy.dash
                    : controller.heroLabel,
              ),
              const _Caps(StrapBatteryCopy.batteryCaps),
            ],
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: loading ? 78 : 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (loading) ...[
                  const _Skeleton(width: 130, height: 78),
                  const Spacer(),
                  const _Skeleton(width: 79, height: 36),
                ] else if (unknown) ...[
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Container(
                        width: 76,
                        height: 12,
                        color: colors.mut,
                      ),
                    ),
                  ),
                  const _Glyph(level: null, muted: true),
                ] else ...[
                  Text(
                    '$level',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsHero,
                      fontWeight: TdWeight.fwBold,
                      color: away ? colors.mut : colors.bg,
                      height: 86 / TdSize.fsHero,
                    ),
                  ),
                  const SizedBox(width: TdSize.sp2),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      StrapBatteryCopy.percent,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum28,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 36 / TdSize.fsNum28,
                      ),
                    ),
                  ),
                  const Spacer(),
                  _Glyph(
                    level: level,
                    muted: away,
                    charging: state == StrapBatteryPageState.charging,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: 32,
            child: Row(
              children: [
                if (loading) ...[
                  const _Skeleton(width: 150, height: 32),
                  const Spacer(),
                  const _Skeleton(width: 70, height: 10),
                ] else ...[
                  if (chip != null) chip,
                  const Spacer(),
                  Text(
                    _rightText(),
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _chip() {
    final level = controller.shownLevel;
    final drain = controller.drainPerDay;
    return switch (state) {
      StrapBatteryPageState.charging => _HeroChip(
        icon: TdIcons.zap,
        label:
            StrapBatteryCopy.fullIn(controller.chargeMinutes) ??
            StrapBatteryCopy.onCharger,
        accent: true,
      ),
      StrapBatteryPageState.historyFailed => const _HeroChip(
        icon: TdIcons.info,
        label: StrapBatteryCopy.noEstimate,
        accent: false,
      ),
      StrapBatteryPageState.unknown => const _HeroChip(
        icon: TdIcons.info,
        label: StrapBatteryCopy.noReading,
        accent: false,
      ),
      StrapBatteryPageState.strapAway => _HeroChip(
        icon: TdIcons.clock3,
        label: StrapBatteryCopy.readAgo(controller.lastReadAgo),
        accent: false,
      ),
      StrapBatteryPageState.offline => _HeroChip(
        icon: TdIcons.clock3,
        label:
            StrapBatteryCopy.daysLeftChip(level, drain) ??
            StrapBatteryCopy.noEstimate,
        accent: false,
      ),
      _ =>
        level != null && drain != null && drain > 0
            ? _HeroChip(
                icon: TdIcons.clock3,
                label: StrapBatteryCopy.daysLeftChip(level, drain)!,
                accent: true,
              )
            : null,
    };
  }

  String _rightText() => switch (state) {
    StrapBatteryPageState.charging => StrapBatteryCopy.onCharger,
    StrapBatteryPageState.historyFailed => StrapBatteryCopy.fromStrap,
    StrapBatteryPageState.unknown => StrapBatteryCopy.neverRead,
    StrapBatteryPageState.strapAway => StrapBatteryCopy.notLive,
    StrapBatteryPageState.offline => StrapBatteryCopy.syncedAgo(
      controller.lastSyncAgo,
      saved: true,
    ),
    _ => StrapBatteryCopy.syncedAgo(controller.lastSyncAgo, saved: false),
  };
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
      decoration: BoxDecoration(
        color: accent ? colors.ac : colors.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: accent ? colors.onac : colors.ink),
          const SizedBox(width: TdSize.sp6),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitle,
              fontWeight: TdWeight.fwBold,
              color: accent ? colors.onac : colors.ink,
              height: 17 / TdSize.fsTitle,
            ),
          ),
        ],
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({
    required this.level,
    this.muted = false,
    this.charging = false,
  });

  final int? level;
  final bool muted;
  final bool charging;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final outline = muted ? colors.mut : colors.bg;
    final fillColor = muted ? colors.mut : colors.ac;
    final filled = level == null
        ? 0.0
        : (64 * level!.clamp(0, 100) / 100).roundToDouble();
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
              border: Border.all(color: outline, width: TdSize.sp2),
            ),
          ),
          Positioned(
            left: 74,
            top: 14,
            child: Container(
              width: 5,
              height: 8,
              decoration: BoxDecoration(
                color: outline,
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
                height: 28,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(TdSize.rBar),
                ),
                child: charging
                    ? Center(
                        child: Icon(TdIcons.zap, size: 20, color: colors.onac),
                      )
                    : null,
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
        color: colors.mut,
        height: 11 / TdSize.fsTiny,
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width, required this.height});
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.mut.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
    );
  }
}

class _ChargingCard extends StatelessWidget {
  const _ChargingCard({required this.controller});
  final StrapBatteryController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final level = controller.shownLevel ?? 0;
    final filled = (level / 10).round().clamp(0, 10);
    final since = controller.chargingSince;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 15),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                StrapBatteryCopy.charging,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (since != null)
                Text(
                  StrapBatteryCopy.since(since),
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
          const SizedBox(height: TdSize.sp10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 10; i++)
                TdDot(
                  kind: i < filled
                      ? DotKind.good
                      : (i == filled ? DotKind.pending : DotKind.empty),
                  size: 20,
                ),
            ],
          ),
          const SizedBox(height: TdSize.sp10),
          Row(
            children: [
              Icon(TdIcons.pause, size: 14, color: colors.acx),
              const SizedBox(width: TdSize.sp6),
              Text(
                StrapBatteryCopy.wearDataPaused,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DrainCard extends StatelessWidget {
  const _DrainCard({required this.controller});
  final StrapBatteryController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final usual = controller.usualDrain ?? 0;
    final now = controller.nowDrain ?? 0;
    final maxDrain = now > 0 ? now : 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                StrapBatteryCopy.drainPerDay,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                StrapBatteryCopy.ratioLabel(controller.drainRatio),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.acx,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          const SizedBox(height: TdSize.sp10),
          _DrainBar(
            label: StrapBatteryCopy.usual,
            value: usual,
            maxValue: maxDrain,
            fill: colors.dg,
          ),
          const SizedBox(height: TdSize.sp10),
          _DrainBar(
            label: StrapBatteryCopy.now,
            value: now,
            maxValue: maxDrain,
            fill: colors.ac,
          ),
          const SizedBox(height: TdSize.sp10),
          SizedBox(
            height: 50,
            child: Row(
              children: [
                Icon(TdIcons.droplet, size: 20, color: colors.acx),
                const SizedBox(width: TdSize.sp12),
                Text(
                  StrapBatteryCopy.allDaySpo2,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                const Spacer(),
                TdToggle(
                  value: controller.allDayChoice,
                  onChanged: controller.setAllDay,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrainBar extends StatelessWidget {
  const _DrainBar({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.fill,
  });
  final String label;
  final int value;
  final int maxValue;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final factor = maxValue == 0 ? 0.0 : value / maxValue;
    return SizedBox(
      height: 17,
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rBarLg),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: factor.clamp(0, 1),
                  child: Container(
                    height: 14,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(TdSize.rBarLg),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: TdSize.sp10),
          SizedBox(
            width: 34,
            child: Text(
              '$value%',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.controller, required this.state});
  final StrapBatteryController controller;
  final StrapBatteryPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == StrapBatteryPageState.loading;
    final failed = state == StrapBatteryPageState.historyFailed;
    final unknown = state == StrapBatteryPageState.unknown;
    final right = loading
        ? StrapBatteryCopy.loading
        : failed
        ? StrapBatteryCopy.unavailable
        : unknown
        ? StrapBatteryCopy.noLevelsYet
        : StrapBatteryCopy.levelAtDayEnd;
    final days = _days();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                StrapBatteryCopy.last14Days,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                right,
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
          const SizedBox(height: TdSize.sp10),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      _weekdayLetter(days[i], i),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsXs,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.dim,
                        height: 13 / TdSize.fsXs,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: TdSize.sp10),
          for (var row = 0; row < 2; row++) ...[
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: _dot(context, days[row * 7 + i], row * 7 + i),
                    ),
                  ),
              ],
            ),
            if (row == 0) const SizedBox(height: TdSize.sp10),
          ],
          if (!loading && !failed && !unknown) ...[
            const SizedBox(height: TdSize.sp10),
            _Legend(),
          ],
        ],
      ),
    );
  }

  List<BatteryHistoryPoint?> _days() {
    final todayKey = shiftDayKey(todayDayKey(now: _now()), 0);
    final points = controller.history.value?.points ?? const [];
    final byDay = <String, BatteryHistoryPoint>{};
    for (final p in points) {
      final wall = istWallClock(p.at);
      if (wall.hour == 18) byDay[dayKeyFor(wall)] = p;
    }
    // Include the latest point per day even if not exactly 18:00, so a
    // single reading a day still draws.
    if (byDay.isEmpty) {
      for (final p in points) {
        byDay[dayKeyFor(istWallClock(p.at))] = p;
      }
    }
    return [
      for (var offset = 13; offset >= 0; offset--)
        byDay[shiftDayKey(todayKey, -offset)],
    ];
  }

  DateTime _now() => controller.nowForView;

  String _weekdayLetter(BatteryHistoryPoint? point, int index) {
    final today = istWallClock(_now()).weekday;
    var weekday = today - (13 - index);
    while (weekday < 1) {
      weekday += 7;
    }
    while (weekday > 7) {
      weekday -= 7;
    }
    return StrapBatteryCopy.weekdayLetters[weekday - 1];
  }

  Widget _dot(BuildContext context, BatteryHistoryPoint? point, int index) {
    final colors = context.td;
    if (state == StrapBatteryPageState.loading) {
      return SizedBox(
        width: 20,
        height: 20,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: colors.well),
        ),
      );
    }
    if (point == null ||
        state == StrapBatteryPageState.historyFailed ||
        state == StrapBatteryPageState.unknown) {
      return const TdDot(kind: DotKind.empty, size: 20);
    }
    final isToday = index == 13;
    final kind = batteryDayKind(point, isToday: isToday);
    return switch (kind) {
      BatteryDayKind.good => const TdDot(kind: DotKind.good, size: 20),
      BatteryDayKind.fair => const TdDot(kind: DotKind.fair, size: 20),
      BatteryDayKind.low => const TdDot(kind: DotKind.low, size: 20),
      BatteryDayKind.empty => const TdDot(kind: DotKind.empty, size: 20),
      BatteryDayKind.charged => Stack(
        alignment: Alignment.center,
        children: [
          const TdDot(kind: DotKind.good, size: 20),
          Icon(TdIcons.zap, size: 12, color: colors.bg),
        ],
      ),
      BatteryDayKind.today => const TdDot(kind: DotKind.today, size: 20),
      BatteryDayKind.todayCharging => Stack(
        alignment: Alignment.center,
        children: [
          const TdDot(kind: DotKind.today, size: 20),
          Icon(TdIcons.zap, size: 12, color: colors.onac),
        ],
      ),
    };
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget key(Widget dot, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot,
        const SizedBox(width: TdSize.sp5),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      ],
    );
    return Row(
      spacing: TdSize.sp12,
      children: [
        key(const TdDot(kind: DotKind.good, size: 10), StrapBatteryCopy.full),
        key(const TdDot(kind: DotKind.fair, size: 10), StrapBatteryCopy.half),
        key(const TdDot(kind: DotKind.low, size: 10), StrapBatteryCopy.low),
        key(
          Icon(TdIcons.zap, size: 11, color: colors.acx),
          StrapBatteryCopy.charged,
        ),
      ],
    );
  }
}

class _Signals extends StatelessWidget {
  const _Signals({required this.controller, required this.state});
  final StrapBatteryController controller;
  final StrapBatteryPageState state;

  @override
  Widget build(BuildContext context) {
    final unknown = state == StrapBatteryPageState.unknown;
    final showCharges =
        state == StrapBatteryPageState.loaded ||
        state == StrapBatteryPageState.offline ||
        state == StrapBatteryPageState.strapAway;
    final history = controller.history.value;
    return Row(
      spacing: TdSize.sp12,
      children: [
        Expanded(
          child: unknown
              ? const TdSignal(
                  label: StrapBatteryCopy.chargedSignal,
                  tone: SignalTone.missing,
                )
              : TdSignal(
                  label: StrapBatteryCopy.chargedSignal,
                  value: StrapBatteryCopy.chargedDate(
                    history?.lastFullChargeAt,
                  ),
                ),
        ),
        Expanded(
          child: unknown
              ? const TdSignal(
                  label: StrapBatteryCopy.drainSignal,
                  tone: SignalTone.missing,
                )
              : TdSignal(
                  label: StrapBatteryCopy.drainSignal,
                  value: StrapBatteryCopy.percentPerDay(controller.drainPerDay),
                ),
        ),
        Expanded(
          child: showCharges
              ? TdSignal(
                  label: StrapBatteryCopy.chargesSignal,
                  value: StrapBatteryCopy.charges(history?.charges14),
                )
              : unknown
              ? const TdSignal(
                  label: StrapBatteryCopy.leftSignal,
                  tone: SignalTone.missing,
                )
              : TdSignal(
                  label: StrapBatteryCopy.leftSignal,
                  value: StrapBatteryCopy.leftSignalValue(
                    controller.shownLevel,
                    controller.drainPerDay,
                  ),
                ),
        ),
      ],
    );
  }
}

class _SignalsSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 58,
      child: Row(
        spacing: TdSize.sp12,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Reminder extends StatelessWidget {
  const _Reminder({required this.controller});
  final StrapBatteryController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sent = controller.reminderSentLabel;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        children: [
          Icon(TdIcons.bell, size: 18, color: colors.acx),
          const SizedBox(width: TdSize.sp12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  StrapBatteryCopy.remindAt15,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                if (sent != null) ...[
                  const SizedBox(height: TdSize.sp1),
                  Text(
                    sent,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ],
            ),
          ),
          TdToggle(
            value: controller.reminderEnabled ?? false,
            onChanged: controller.setReminder,
          ),
        ],
      ),
    );
  }
}
