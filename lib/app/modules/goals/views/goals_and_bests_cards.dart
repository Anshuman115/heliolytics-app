// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_copy.dart';

TextStyle _sans(
  double size,
  FontWeight weight,
  Color color, {
  double? height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

TextStyle _caps(Color color) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwMedium,
  color: color,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

/// One row of a card: its caps caption on the left and a value on the right.
class BestsCaptionRow extends StatelessWidget {
  const BestsCaptionRow({
    super.key,
    required this.caption,
    this.value,
    this.accent = false,
  });

  final String caption;
  final String? value;

  /// Draws the value in the accent ink, as the to-go counts do.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 15,
      child: Row(
        children: [
          Text(caption, style: _caps(colors.mut)),
          const Spacer(),
          if (value != null)
            Text(
              value!,
              style: _sans(
                TdSize.fsSm,
                TdWeight.fwBold,
                accent ? colors.acx : colors.mut,
              ),
            ),
        ],
      ),
    );
  }
}

/// The week's workouts for today's Monday-first week.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final goal = controller.weekGoal;
    final count = controller.weekCount;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          BestsCaptionRow(
            caption: GoalsAndBestsCopy.thisWeek,
            value: GoalsAndBestsCopy.toGo(controller.weekLeft),
            accent: true,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp14,
            children: [
              Text(
                '$count',
                style: _sans(
                  TdSize.fsHero,
                  TdWeight.fwBold,
                  colors.ink,
                  height: 86 / TdSize.fsHero,
                ),
              ),
              if (goal > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [
                      Text(
                        GoalsAndBestsCopy.ofWorkouts(goal),
                        style: _sans(
                          TdSize.fsBodyLg,
                          TdWeight.fwBold,
                          colors.mut,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                      Row(
                        spacing: TdSize.sp8,
                        children: [
                          for (var index = 0; index < goal; index++)
                            _workoutDot(
                              colors,
                              done: index < count,
                              next: index == count,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < GoalsAndBestsCopy.weekDays; index++)
                _Day(
                  letter: GoalsAndBestsCopy.dayLetters[index],
                  done: controller.weekDots[index],
                  today: index == controller.todayIndex,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _workoutDot(
    TdColors colors, {
    required bool done,
    required bool next,
  }) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? colors.dg : null,
        border: done
            ? null
            : Border.all(
                color: next ? colors.acx : colors.dl,
                width: 2,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
      ),
    );
  }
}

/// One day of the week strip: a 12 px dot and its letter.
class _Day extends StatelessWidget {
  const _Day({required this.letter, required this.done, required this.today});

  final String letter;
  final bool done;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp6,
      children: [
        SizedBox(
          width: 12,
          height: 12,
          child: done
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dg,
                    shape: BoxShape.circle,
                  ),
                )
              : (today
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: colors.ac, width: 2),
                            ),
                          ),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.dg,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      )
                    : Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.dl, width: 1.5),
                        ),
                      )),
        ),
        Text(
          letter,
          style: _sans(
            TdSize.fsCaption,
            today ? TdWeight.fwBold : TdWeight.fwMedium,
            today ? colors.ink : colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      ],
    );
  }
}

/// The run of weeks that met the goal, oldest first.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final best = controller.bestStreak;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          BestsCaptionRow(
            caption: GoalsAndBestsCopy.weeksInARow,
            value: best == null ? null : GoalsAndBestsCopy.best(best),
          ),
          Text(
            GoalsAndBestsCopy.weeks(controller.streakWeeks),
            style: _sans(
              TdSize.fsH2,
              TdWeight.fwBold,
              colors.ink,
              height: 33 / TdSize.fsH2,
            ),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (
                var index = 0;
                index < GoalsAndBestsCopy.streakWeeks;
                index++
              )
                _streakDot(colors, index),
            ],
          ),
        ],
      ),
    );
  }

  Widget _streakDot(TdColors colors, int index) {
    final thisWeek = index == controller.thisWeekSlot;
    final met = controller.streakDots[index];
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: thisWeek ? null : (met ? colors.dg : colors.dl),
        border: thisWeek
            ? Border.all(
                color: colors.acx,
                width: 2,
                strokeAlign: BorderSide.strokeAlignInside,
              )
            : null,
      ),
    );
  }
}

/// The six personal bests in two rows of three.
class BestsCard extends StatelessWidget {
  const BestsCard({
    super.key,
    required this.controller,
    this.showDistanceNote = true,
  });

  final GoalsAndBestsController controller;
  final bool showDistanceNote;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final kinds = BestKind.values;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          BestsCaptionRow(
            caption: GoalsAndBestsCopy.personalBests,
            value: GoalsAndBestsCopy.bestsSet(controller.bestsSet),
          ),
          for (var row = 0; row < kinds.length ~/ 3; row++)
            Row(
              spacing: TdSize.sp8,
              children: [
                for (final kind in kinds.skip(row * 3).take(3))
                  Expanded(
                    child: _BestTile(
                      kind: kind,
                      best: controller.best(kind),
                      onTap: () => controller.openBest(kind),
                    ),
                  ),
              ],
            ),
          if (showDistanceNote)
            Row(
              spacing: TdSize.sp8,
              children: [
                Icon(TdIcons.smartphone, size: 16, color: colors.acx),
                Text(
                  GoalsAndBestsCopy.distanceNote,
                  style: _sans(
                    TdSize.fsLabel,
                    TdWeight.fwRegular,
                    colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BestTile extends StatelessWidget {
  const _BestTile({required this.kind, required this.best, this.onTap});

  final BestKind kind;
  final PersonalBest? best;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final set = best?.isSet ?? false;
    final tile = Container(
      height: set ? 71 : 67,
      padding: EdgeInsets.all(set ? TdSize.sp9 : TdSize.sp8),
      decoration: BoxDecoration(
        color: set ? colors.well : null,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp3,
        children: [
          Text(
            GoalsAndBestsCopy.bestLabel(kind),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
              height: 11 / TdSize.fsTiny,
            ),
          ),
          if (set)
            Text(
              GoalsAndBestsCopy.bestValue(best!.value!, best!.unit),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(
                TdSize.fsTitle,
                TdWeight.fwBold,
                colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            )
          else
            SizedBox(
              width: 44,
              height: 18,
              child: CustomPaint(
                painter: _DashedBorderPainter(
                  color: colors.df,
                  radius: TdSize.r5,
                ),
              ),
            ),
          Text(
            set
                ? (best!.label ?? GoalsAndBestsCopy.bestDay(best!.dayKey))
                : GoalsAndBestsCopy.notSetYet,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(
              TdSize.fsCaption,
              TdWeight.fwRegular,
              set ? colors.mut : colors.dim,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
    if (set) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: tile,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: _DashedBorderPainter(
          color: colors.df,
          radius: TdSize.rTile,
        ),
        child: tile,
      ),
    );
  }
}

/// A 1 px dashed rounded border, as the unset best tiles wear.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 4, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 3;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

/// The badge closest to being earned, with its progress ring.
class NextBadgeCard extends StatelessWidget {
  const NextBadgeCard({super.key, required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final badge = controller.nextBadge;
    if (badge == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp14,
        children: [
          BestsCaptionRow(
            caption: GoalsAndBestsCopy.nextBadge,
            value: GoalsAndBestsCopy.toGo(controller.nextBadgeLeft),
            accent: true,
          ),
          Row(
            spacing: TdSize.sp14,
            children: [
              _BadgeRing(have: badge.have, need: badge.need),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp4,
                  children: [
                    Text(
                      GoalsAndBestsCopy.badgeName(badge),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(
                        TdSize.fsH2,
                        TdWeight.fwBold,
                        colors.ink,
                        height: 28 / TdSize.fsH2,
                      ),
                    ),
                    Text(
                      GoalsAndBestsCopy.badgeDone(badge.have, badge.need),
                      style: _sans(
                        TdSize.fsBody,
                        TdWeight.fwRegular,
                        colors.mut,
                        height: 17 / TdSize.fsBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < 10; index++)
                _segments(colors, index, badge.have / badge.need),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segments(TdColors colors, int index, double fraction) {
    final filled = (fraction * 10).floor();
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: index < filled ? colors.dg : null,
        border: index < filled
            ? null
            : Border.all(
                color: index == filled ? colors.acx : colors.dl,
                width: 2,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
      ),
    );
  }
}

/// The 64 px ring with the badge's target in its middle.
class _BadgeRing extends StatelessWidget {
  const _BadgeRing({required this.have, required this.need});

  final int have;
  final int need;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: 64,
      height: 64,
      child: CustomPaint(
        painter: _RingPainter(
          track: colors.dl,
          progress: colors.acx,
          fraction: need <= 0 ? 0 : (have / need).clamp(0, 1),
        ),
        child: Center(
          child: Text(
            '$need',
            style: _sans(
              TdSize.fsH2,
              TdWeight.fwBold,
              colors.mut,
              height: 27 / TdSize.fsH2,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.track,
    required this.progress,
    required this.fraction,
  });

  final Color track;
  final Color progress;
  final double fraction;

  static const double _stroke = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(_stroke / 2);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = track;
    canvas.drawArc(inset, 0, math.pi * 2, false, trackPaint);
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.butt
      ..color = progress;
    canvas.drawArc(
      Rect.fromCircle(center: rect.center, radius: inset.width / 2),
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction ||
      old.track != track ||
      old.progress != progress;
}

/// The badge shelf count and the All badges link, drawn without a strip until
/// the badge catalog lands.
class BadgesCard extends StatelessWidget {
  const BadgesCard({super.key, required this.controller, this.onAllBadges});

  final GoalsAndBestsController controller;
  final VoidCallback? onAllBadges;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          BestsCaptionRow(
            caption: GoalsAndBestsCopy.badges,
            value: GoalsAndBestsCopy.earned(
              controller.badgesEarned,
              controller.badgesTotal,
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAllBadges,
            child: SizedBox(
              height: 18,
              child: Row(
                children: [
                  Text(
                    GoalsAndBestsCopy.allBadges,
                    style: _sans(
                      TdSize.fsValue,
                      TdWeight.fwMedium,
                      colors.ink,
                      height: 18 / TdSize.fsValue,
                    ),
                  ),
                  const Spacer(),
                  Icon(TdIcons.chevronRight, size: 18, color: colors.mut),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three link rows: the weekly goal sheet, last week's recap and the
/// celebration switch.
class BestsRowsCard extends StatelessWidget {
  const BestsRowsCard({
    super.key,
    required this.controller,
    required this.onGoals,
  });

  final GoalsAndBestsController controller;
  final VoidCallback onGoals;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final goal = controller.weeklyWorkoutGoal;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          _Row(
            icon: TdIcons.target,
            label: GoalsAndBestsCopy.goals,
            value: goal == null
                ? GoalsAndBestsCopy.notSet
                : GoalsAndBestsCopy.workoutsAWeek(goal),
            onTap: onGoals,
            first: true,
          ),
          const _Row(
            icon: TdIcons.calendarDays,
            label: GoalsAndBestsCopy.lastWeek,
            value: GoalsAndBestsCopy.recap,
          ),
          const _Row(
            icon: TdIcons.sparkles,
            label: GoalsAndBestsCopy.celebrations,
            value: GoalsAndBestsCopy.on,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.first = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp20),
        decoration: BoxDecoration(
          border: first
              ? null
              : Border(top: BorderSide(color: colors.line, width: 1)),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 20, color: colors.acx),
            Expanded(
              child: Text(
                label,
                style: _sans(
                  TdSize.fsValue,
                  TdWeight.fwMedium,
                  colors.ink,
                  height: 19 / TdSize.fsValue,
                ),
              ),
            ),
            Text(
              value,
              style: _sans(
                TdSize.fsValue,
                TdWeight.fwRegular,
                colors.mut,
                height: 18 / TdSize.fsValue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The offline strip above the cards, with its Retry action.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final savedAt = controller.savedCopyAt;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rChip),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(TdIcons.cloudOff, size: 20, color: colors.onac),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  GoalsAndBestsCopy.offlineTitle,
                  style: _sans(
                    TdSize.fsBody,
                    TdWeight.fwBold,
                    colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  savedAt == null ? '' : GoalsAndBestsCopy.showingCopy(savedAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    TdSize.fsCaption,
                    TdWeight.fwRegular,
                    colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.load,
            child: Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp8,
                horizontal: TdSize.sp11,
              ),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                GoalsAndBestsCopy.retry,
                style: _sans(
                  TdSize.fsCaption,
                  TdWeight.fwBold,
                  colors.bg,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three cards the page draws while the read runs.
class BestsLoading extends StatelessWidget {
  const BestsLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _SkeletonCard(
          height: 170,
          children: [
            const BestsCaptionRow(caption: GoalsAndBestsCopy.thisWeek),
            const SizedBox(height: TdSize.sp13),
            Row(
              children: [
                _bar(colors, 70, 80),
                const SizedBox(width: TdSize.sp14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp10,
                  children: [
                    _bar(colors, 120, 12),
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        for (var index = 0; index < 4; index++)
                          _dot(colors, 22),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: TdSize.sp14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var index = 0; index < 7; index++) _dot(colors, 12),
              ],
            ),
          ],
        ),
        _SkeletonCard(
          height: 115,
          children: [
            const BestsCaptionRow(caption: GoalsAndBestsCopy.weeksInARow),
            const SizedBox(height: TdSize.sp12),
            _bar(colors, 110, 24),
            const SizedBox(height: TdSize.sp12),
            Row(
              spacing: TdSize.sp8,
              children: [
                for (var index = 0; index < 12; index++) _dot(colors, 16),
              ],
            ),
          ],
        ),
        _SkeletonCard(
          height: 195,
          children: [
            const BestsCaptionRow(caption: GoalsAndBestsCopy.personalBests),
            const SizedBox(height: TdSize.sp10),
            for (var row = 0; row < 2; row++) ...[
              Row(
                spacing: TdSize.sp8,
                children: [
                  for (var index = 0; index < 3; index++)
                    Expanded(
                      child: Container(
                        height: 62,
                        decoration: BoxDecoration(
                          color: colors.well,
                          borderRadius: BorderRadius.circular(TdSize.rTile),
                        ),
                      ),
                    ),
                ],
              ),
              if (row == 0) const SizedBox(height: TdSize.sp10),
            ],
          ],
        ),
      ],
    );
  }

  Widget _bar(TdColors colors, double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: colors.well,
      borderRadius: BorderRadius.circular(TdSize.rTile),
    ),
  );

  Widget _dot(TdColors colors, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: colors.dl, shape: BoxShape.circle),
  );
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.height, required this.children});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// The failed card and the quiet card under it.
class BestsFailed extends StatelessWidget {
  const BestsFailed({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp64 * 2 + TdSize.sp22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Container(
            padding: const EdgeInsets.all(TdSize.sp20),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.ac,
                      borderRadius: BorderRadius.circular(TdSize.rLg),
                    ),
                    child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
                  ),
                ),
                Text(
                  GoalsAndBestsCopy.failedTitle,
                  style: _sans(
                    TdSize.fsH2,
                    TdWeight.fwBold,
                    colors.ink,
                    height: 31 / TdSize.fsH2,
                  ),
                ),
                Text(
                  GoalsAndBestsCopy.failedBody,
                  style: _sans(
                    TdSize.fsBodyLg,
                    TdWeight.fwRegular,
                    colors.mut,
                    height: 18 / TdSize.fsBodyLg,
                  ),
                ),
                TdButton(
                  label: GoalsAndBestsCopy.tryAgain,
                  icon: TdIcons.refreshCw,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp18,
              horizontal: TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp10,
              children: [
                _ghost(colors, 80, 10),
                _ghost(colors, 220, 34),
                _ghost(colors, 150, 10),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ghost(TdColors colors, double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: colors.well,
      borderRadius: BorderRadius.circular(TdSize.rSm),
    ),
  );
}

/// The about sheet: what the week counts, what a best needs and what badges
/// never do.
class BestsAboutSheet extends StatelessWidget {
  const BestsAboutSheet({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 250,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp10,
              TdSize.sp20,
              TdSize.sp22,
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
                const SizedBox(
                  height: TdSize.sp8,
                  child: Center(child: TdGrabHandle()),
                ),
                Text(
                  GoalsAndBestsCopy.aboutTitle,
                  style: _sans(
                    TdSize.fsH3,
                    TdWeight.fwBold,
                    colors.ink,
                    height: 28 / TdSize.fsH3,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp10,
                  children: [
                    _line(
                      colors,
                      TdIcons.timer,
                      GoalsAndBestsCopy.aboutWorkouts,
                    ),
                    _line(
                      colors,
                      TdIcons.calendarDays,
                      GoalsAndBestsCopy.aboutTwoADay,
                    ),
                    _line(
                      colors,
                      TdIcons.smartphone,
                      GoalsAndBestsCopy.aboutDistance,
                    ),
                    _line(colors, TdIcons.award, GoalsAndBestsCopy.aboutBadges),
                  ],
                ),
                TdButton(label: GoalsAndBestsCopy.gotIt, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _line(TdColors colors, IconData icon, String text) => Row(
    spacing: TdSize.sp8,
    children: [
      Icon(icon, size: 16, color: colors.acx),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _sans(
            TdSize.fsLabel,
            TdWeight.fwRegular,
            colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    ],
  );
}

/// The best sheet: the medal, the best's name, its value, the day and served
/// label, and how the best is measured, with Done below.
class BestSheet extends StatelessWidget {
  const BestSheet({super.key, required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final kind = controller.bestSheetKind.value;
    if (kind == null) return const SizedBox.shrink();
    final best = controller.bestSheet.value;
    final set = best?.isSet ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeBest,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp10,
              TdSize.sp20,
              TdSize.sp22,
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
                const SizedBox(
                  height: TdSize.sp8,
                  child: Center(child: TdGrabHandle()),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    TdSize.sp6,
                    0,
                    TdSize.sp4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: TdSize.sp8,
                    children: [
                      _medal(colors, set),
                      Text(
                        GoalsAndBestsCopy.personalBest,
                        style: _sans(
                          TdSize.fsCaption,
                          TdWeight.fwMedium,
                          colors.mut,
                          height: 13 / TdSize.fsCaption,
                        ).copyWith(letterSpacing: TdSize.lsCaps),
                      ),
                      Text(
                        GoalsAndBestsCopy.bestName(kind),
                        textAlign: TextAlign.center,
                        style: _sans(
                          TdSize.fsHand,
                          TdWeight.fwBold,
                          colors.ink,
                          height: 28 / TdSize.fsHand,
                        ).copyWith(letterSpacing: -0.5),
                      ),
                      if (set)
                        Text(
                          GoalsAndBestsCopy.bestValue(best!.value!, best.unit),
                          style: _sans(
                            TdSize.fsNum48,
                            TdWeight.fwBold,
                            colors.ink,
                            height: 1,
                          ).copyWith(letterSpacing: -2),
                        )
                      else
                        SizedBox(
                          width: 120,
                          height: 40,
                          child: CustomPaint(
                            painter: _DashedBorderPainter(
                              color: colors.df,
                              radius: TdSize.rMd,
                            ),
                          ),
                        ),
                      Text(
                        set
                            ? GoalsAndBestsCopy.bestMoment(best!)
                            : GoalsAndBestsCopy.notSetYet,
                        textAlign: TextAlign.center,
                        style: _sans(
                          TdSize.fsBody,
                          TdWeight.fwRegular,
                          colors.mut,
                          height: 18 / TdSize.fsBody,
                        ),
                      ),
                      if (!set || best?.how != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: TdSize.sp6,
                          children: [
                            Icon(
                              TdIcons.smartphone,
                              size: 16,
                              color: colors.acx,
                            ),
                            Text(
                              set ? best!.how! : GoalsAndBestsCopy.carryPhone,
                              style: _sans(
                                TdSize.fsLabel,
                                TdWeight.fwRegular,
                                colors.mut,
                                height: 17 / TdSize.fsLabel,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                TdButton(
                  label: GoalsAndBestsCopy.done,
                  onPressed: controller.closeBest,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _medal(TdColors colors, bool set) {
    final icon = Icon(
      TdIcons.medal,
      size: 37,
      color: set ? colors.bg : colors.dim,
    );
    if (set) {
      return Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(shape: BoxShape.circle, color: colors.dg),
        alignment: Alignment.center,
        child: icon,
      );
    }
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.dl, width: 1.5),
      ),
      alignment: Alignment.center,
      child: icon,
    );
  }
}
