// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap_wear/controllers/strap_wear_controller.dart';
import 'package:heliolytics/app/modules/strap_wear/views/strap_wear_copy.dart';

/// Strap › Wear: the wear word hero, today's hour bars, the last 7 days and
/// the off-body reminder, with the loose-fit tips on the loose frame.
class StrapWearView extends GetView<StrapWearController> {
  const StrapWearView({super.key});

  static const Set<StrapWearPageState> _offTone = {
    StrapWearPageState.looseFit,
    StrapWearPageState.offWrist,
    StrapWearPageState.partDay,
    StrapWearPageState.noData,
    StrapWearPageState.historyFailed,
    StrapWearPageState.offline,
    StrapWearPageState.strapAway,
    StrapWearPageState.noPermission,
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
              const StrapHeader(title: StrapWearCopy.title),
              if (_banner(state) != null) _banner(state)!,
              _Hero(controller: controller, state: state),
              _TodayCard(controller: controller, state: state),
              if (state == StrapWearPageState.looseFit)
                _FitCard(controller: controller)
              else ...[
                _WeekCard(controller: controller, state: state),
                if (_showSetting(state))
                  _OffBodySetting(controller: controller),
              ],
              const Spacer(),
              if (note != WearFooterNote.none)
                Center(
                  child: TdHandNote(
                    StrapWearCopy.footer(note),
                    size: TdHandNoteSize.h2,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  bool _showSetting(StrapWearPageState state) =>
      state != StrapWearPageState.loading &&
      state != StrapWearPageState.historyFailed;

  Widget? _banner(StrapWearPageState state) => switch (state) {
    StrapWearPageState.offline => TdBanner(
      icon: TdIcons.wifiOff,
      title: StrapWearCopy.offlineTitle,
      subtitle: StrapWearCopy.showingSavedCopy,
      actionLabel: StrapWearCopy.retry,
      onAction: controller.retryHistory,
    ),
    StrapWearPageState.historyFailed => TdBanner(
      icon: TdIcons.cloudOff,
      title: StrapWearCopy.historyFailedTitle,
      subtitle: StrapWearCopy.cloudDidNotAnswer,
      actionLabel: StrapWearCopy.retry,
      onAction: controller.retryHistory,
    ),
    StrapWearPageState.noPermission => TdBanner(
      icon: TdIcons.bellOff,
      title: StrapWearCopy.noPermissionTitle,
      subtitle: StrapWearCopy.allowNotifications,
      actionLabel: StrapWearCopy.allow,
      onAction: controller.allowNotifications,
    ),
    StrapWearPageState.strapAway => TdBanner(
      icon: TdIcons.bluetoothOff,
      title: StrapWearCopy.strapNotConnected,
      subtitle: StrapWearCopy.wearUnknownNow,
      actionLabel: StrapWearCopy.scan,
      onAction: controller.scanStrap,
    ),
    StrapWearPageState.offWrist => TdBanner(
      icon: TdIcons.watch,
      title: StrapWearCopy.offTitle,
      subtitle: StrapWearCopy.trackingPausedSince(controller.offSince),
      actionLabel: StrapWearCopy.find,
      onAction: controller.buzzFind,
    ),
    StrapWearPageState.looseFit => const TdBanner(
      icon: TdIcons.ruler,
      title: StrapWearCopy.looseTitle,
      subtitle: StrapWearCopy.signalKeepsDropping,
      actionLabel: StrapWearCopy.tips,
    ),
    StrapWearPageState.partDay || StrapWearPageState.noData => TdBanner(
      icon: TdIcons.clock3,
      title: StrapWearCopy.partDayTitle,
      subtitle: StrapWearCopy.scoresNeedLine(controller.scoringFloorMin),
      actionLabel: StrapWearCopy.why,
      onAction: controller.retryHistory,
    ),
    _ => null,
  };
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapWearController controller;
  final StrapWearPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == StrapWearPageState.loading;
    final away = state == StrapWearPageState.strapAway;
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
                    ? StrapWearCopy.dash
                    : controller.heroLabel,
              ),
              const _Caps(StrapWearCopy.wearCaps),
            ],
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: 56,
            child: loading
                ? const _Skeleton(width: 210, height: 52)
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      StrapWearCopy.heroWord(state),
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum56,
                        fontWeight: TdWeight.fwBold,
                        letterSpacing: -2.5,
                        color: away ? colors.mut : colors.bg,
                        height: 1,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: 32,
            child: loading
                ? const Row(
                    children: [
                      _Skeleton(width: 150, height: 32),
                      Spacer(),
                      _Skeleton(width: 70, height: 10),
                    ],
                  )
                : Row(
                    children: [
                      _chip(),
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
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip() => switch (state) {
    // Open design state 'no data' pending owner approval (ticket 181)
    // Drawn as the part-day frame without the worn text.
    StrapWearPageState.noData => const SizedBox.shrink(),
    StrapWearPageState.charging => const _HeroChip(
      icon: TdIcons.zap,
      label: StrapWearCopy.onCharger,
      accent: true,
    ),
    StrapWearPageState.historyFailed => const _HeroChip(
      icon: TdIcons.info,
      label: StrapWearCopy.noHistory,
      accent: false,
    ),
    StrapWearPageState.strapAway => _HeroChip(
      icon: TdIcons.clock3,
      label: StrapWearCopy.seenAgo(controller.savedAgo),
      accent: false,
    ),
    StrapWearPageState.offline => const _HeroChip(
      icon: TdIcons.clock3,
      label: StrapWearCopy.savedCopy,
      accent: false,
    ),
    StrapWearPageState.offWrist => _HeroChip(
      icon: TdIcons.clock3,
      label: StrapWearCopy.offLine(controller.offMinutes),
      accent: true,
    ),
    StrapWearPageState.looseFit => const _HeroChip(
      icon: TdIcons.signal,
      label: StrapWearCopy.weakSignal,
      accent: true,
    ),
    StrapWearPageState.partDay => _HeroChip(
      icon: TdIcons.watch,
      label: StrapWearCopy.wornLine(controller.shownWornMin),
      accent: true,
    ),
    _ => const _HeroChip(
      icon: TdIcons.check,
      label: StrapWearCopy.goodContact,
      accent: true,
    ),
  };

  String _rightText() => switch (state) {
    StrapWearPageState.charging => StrapWearCopy.wearDataPaused,
    StrapWearPageState.historyFailed => StrapWearCopy.fromStrap,
    StrapWearPageState.strapAway => StrapWearCopy.notLive,
    StrapWearPageState.offline => StrapWearCopy.savedAgo(controller.savedAgo),
    StrapWearPageState.offWrist => StrapWearCopy.sinceTime(controller.offSince),
    StrapWearPageState.looseFit =>
      controller.weakSince != null
          ? StrapWearCopy.since(controller.weakSince!)
          : StrapWearCopy.sinceTime(
              controller.today.value?.segments.lastOrNull?.start,
            ),
    StrapWearPageState.partDay || StrapWearPageState.noData =>
      StrapWearCopy.needsLine(controller.scoringFloorMin),
    _ => StrapWearCopy.sinceTime(
      controller.today.value?.segments
          .where((s) => s.state == 'worn')
          .lastOrNull
          ?.start,
    ),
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

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.controller, required this.state});

  final StrapWearController controller;
  final StrapWearPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == StrapWearPageState.loading;
    final failed = state == StrapWearPageState.historyFailed;
    final away = state == StrapWearPageState.strapAway;
    final right = loading
        ? StrapWearCopy.loading
        : failed
        ? StrapWearCopy.unavailable
        : away
        ? StrapWearCopy.untilTime(controller.latestSegmentEnd)
        : state == StrapWearPageState.looseFit
        ? StrapWearCopy.weakLine(controller.weakMinutes)
        : state == StrapWearPageState.noData
        ? ''
        : StrapWearCopy.wornLine(controller.shownWornMin);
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
                StrapWearCopy.today,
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
          const SizedBox(height: TdSize.sp8),
          SizedBox(
            height: 34,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp4,
              children: [
                for (var hour = 0; hour < 24; hour++)
                  _hourBar(
                    hour,
                    colors.dg,
                    colors.df,
                    colors.dl,
                    colors.ac,
                    colors.well,
                  ),
              ],
            ),
          ),
          if (!loading) ...[const SizedBox(height: TdSize.sp8), _HourAxis()],
          if (!loading && !failed) ...[
            const SizedBox(height: TdSize.sp8),
            const _HourLegend(),
          ],
        ],
      ),
    );
  }

  Widget _hourBar(
    int hour,
    Color dg,
    Color df,
    Color dl,
    Color ac,
    Color well,
  ) {
    final colors = _BarColors(dg, df, dl, ac, well);
    if (state == StrapWearPageState.loading) {
      const heights = <double>[18, 26, 12, 30, 22, 16];
      return Container(
        width: 8,
        height: heights[hour % heights.length],
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rBar),
        ),
      );
    }
    if (state == StrapWearPageState.historyFailed) {
      return Container(
        width: 8,
        height: 10,
        decoration: BoxDecoration(
          border: Border.all(color: colors.dl, width: 1.5),
          borderRadius: BorderRadius.circular(TdSize.rBar),
        ),
      );
    }
    final kind = controller.hourKinds[hour];
    final (color, height, ring) = switch (kind) {
      WearHourKind.worn => (colors.dg, 34.0, false),
      WearHourKind.weak => (colors.df, 22.0, false),
      WearHourKind.off => (colors.dl, 10.0, false),
      WearHourKind.charging => (colors.dl, 10.0, false),
      // A gap has no wear evidence: the empty track, no fill, no legend entry.
      WearHourKind.gap => (colors.well, 34.0, false),
      WearHourKind.accent => (colors.ac, 34.0, false),
      WearHourKind.upcoming => (colors.dl, 10.0, true),
    };
    return Container(
      width: 8,
      height: height,
      decoration: BoxDecoration(
        color: ring ? null : color,
        border: ring ? Border.all(color: colors.dl, width: 1.5) : null,
        borderRadius: BorderRadius.circular(TdSize.rBar),
      ),
    );
  }
}

class _HourAxis extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final label in StrapWearCopy.hourAxis)
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
              height: 11 / TdSize.fsTiny,
            ),
          ),
      ],
    );
  }
}

class _HourLegend extends StatelessWidget {
  const _HourLegend();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: TdSize.sp8,
          height: TdSize.sp8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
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
        key(colors.dg, StrapWearCopy.hourWorn),
        key(colors.df, StrapWearCopy.hourWeak),
        key(colors.dl, StrapWearCopy.hourOff),
      ],
    );
  }
}

class _BarColors {
  const _BarColors(this.dg, this.df, this.dl, this.ac, this.well);
  final Color dg;
  final Color df;
  final Color dl;
  final Color ac;
  final Color well;
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.controller, required this.state});

  final StrapWearController controller;
  final StrapWearPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == StrapWearPageState.loading;
    final failed = state == StrapWearPageState.historyFailed;
    final right = loading
        ? StrapWearCopy.loading
        : failed
        ? StrapWearCopy.unavailable
        : StrapWearCopy.fullDayLine;
    final todayKey = todayDayKey(now: controller.nowForView);
    final days = [
      for (var offset = 6; offset >= 0; offset--)
        shiftDayKey(todayKey, -offset),
    ];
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
                StrapWearCopy.last7Days,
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
                  child: Center(child: _dayDot(days[i], i == 6, colors.well)),
                ),
            ],
          ),
          const SizedBox(height: TdSize.sp6),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      _weekdayLetter(days[i]),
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
        ],
      ),
    );
  }

  Widget _dayDot(String dayKey, bool isToday, Color well) {
    if (state == StrapWearPageState.loading) {
      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(shape: BoxShape.circle, color: well),
      );
    }
    if (isToday) return const TdDot(kind: DotKind.today, size: 20);
    if (state == StrapWearPageState.historyFailed) {
      return const TdDot(kind: DotKind.empty, size: 20);
    }
    return switch (controller.dayKindFor(dayKey)) {
      WearDayKind.good => const TdDot(kind: DotKind.good, size: 20),
      WearDayKind.fair => const TdDot(kind: DotKind.fair, size: 20),
      WearDayKind.low => const TdDot(kind: DotKind.low, size: 20),
      WearDayKind.empty => const TdDot(kind: DotKind.empty, size: 20),
    };
  }

  String _weekdayLetter(String dayKey) {
    final date = dayKeyToDate(dayKey);
    return StrapWearCopy.weekdayLetters[date.weekday - 1];
  }
}

class _FitCard extends StatelessWidget {
  const _FitCard({required this.controller});

  final StrapWearController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final score = controller.contactScore ?? 2;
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
                StrapWearCopy.fit,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                StrapWearCopy.contactLine(score),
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
          const SizedBox(height: TdSize.sp8),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var i = 0; i < 5; i++)
                TdDot(kind: i < score ? DotKind.good : DotKind.empty, size: 20),
            ],
          ),
          const SizedBox(height: TdSize.sp8),
          const _FitRow(
            icon: TdIcons.ruler,
            label: StrapWearCopy.tightenOneNotch,
          ),
          const _FitRow(
            icon: TdIcons.watch,
            label: StrapWearCopy.wearAboveBone,
          ),
        ],
      ),
    );
  }
}

class _FitRow extends StatelessWidget {
  const _FitRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.acx),
          const SizedBox(width: TdSize.sp12),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: colors.ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
        ],
      ),
    );
  }
}

class _OffBodySetting extends StatelessWidget {
  const _OffBodySetting({required this.controller});

  final StrapWearController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final subtitle = controller.state == StrapWearPageState.noPermission
        ? StrapWearCopy.strapStillBuzzes
        : StrapWearCopy.buzzedAt(controller.reminderBuzzedAt);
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
          Icon(TdIcons.bellRing, size: 18, color: colors.acx),
          const SizedBox(width: TdSize.sp12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  StrapWearCopy.offBodyReminder,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const SizedBox(height: TdSize.sp1),
                Text(
                  subtitle,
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
          TdToggle(
            value: controller.reminderEnabled ?? false,
            onChanged: controller.setReminderEnabled,
          ),
        ],
      ),
    );
  }
}
