// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart' hide Badge;
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/modules/goals/controllers/badges_controller.dart';
import 'package:heliolytics/app/modules/goals/views/badges_copy.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_copy.dart';

/// The icon a badge's served key draws; an unknown key draws the award.
IconData badgeIcon(String? key) => switch (key) {
  'activity' => TdIcons.activity,
  'footprints' => TdIcons.footprints,
  'flag' => TdIcons.flag,
  'house' => TdIcons.house,
  'dumbbell' => TdIcons.dumbbell,
  'target' => TdIcons.target,
  'route' => TdIcons.route,
  'trending-up' => TdIcons.trendingUp,
  'timer' => TdIcons.timer,
  'sunrise' => TdIcons.sunrise,
  'mountain' => TdIcons.mountain,
  'bike' => TdIcons.bike,
  'medal' => TdIcons.medal,
  _ => TdIcons.award,
};

/// Goals & recaps > Badges: the earned count, the three groups of badge chips,
/// each badge's sheet and the toast for the badges earned since the last visit.
class BadgesView extends GetView<BadgesController> {
  const BadgesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      return Stack(
        fit: StackFit.expand,
        children: [
          TdScreen(
            top: const Padding(
              padding: EdgeInsets.only(top: TdSize.sp18, bottom: TdSize.sp10),
              child: _BackBar(),
            ),
            padding: TdScreen.screenPadding.copyWith(top: 0),
            bottom: _bottom(context, state),
            child: _body(state),
          ),
          if (state == BadgesPageState.badgeSheet ||
              state == BadgesPageState.lockedSheet)
            _BadgeSheet(
              badge: controller.openBadgeValue!,
              onClose: controller.closeSheet,
            ),
        ],
      );
    });
  }

  Widget? _bottom(BuildContext context, BadgesPageState state) =>
      switch (state) {
        BadgesPageState.loading => const TdHandNote(BadgesCopy.noteLoading),
        BadgesPageState.failed => const TdHandNote(BadgesCopy.noteFailed),
        BadgesPageState.groups => _groupsFooter(context),
        BadgesPageState.badgeSheet || BadgesPageState.lockedSheet => null,
      };

  /// The just-earned note and toast, drawn under the groups.
  Widget? _groupsFooter(BuildContext context) {
    final justEarned = controller.justEarned;
    final toast = controller.toastBadge.value;
    if (justEarned.isEmpty && toast == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (justEarned.isNotEmpty) const TdHandNote(BadgesCopy.noteJustEarned),
        if (controller.showToast && toast != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.dismissToast,
            child: TdToast(
              icon: TdIcons.award,
              label: BadgesCopy.toast(toast.name ?? toast.id),
              iconColor: context.td.acx,
            ),
          ),
      ],
    );
  }

  Widget _body(BadgesPageState state) => switch (state) {
    BadgesPageState.loading => const _Loading(),
    BadgesPageState.failed => _Failed(onRetry: controller.retry),
    BadgesPageState.badgeSheet || BadgesPageState.lockedSheet => _groups(),
    BadgesPageState.groups => _groups(),
  };

  Widget _groups() {
    final justEarned = controller.justEarned.map((badge) => badge.id).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Hero(earned: controller.earnedCount, total: controller.totalCount),
        for (final group in controller.groups)
          _GroupCard(
            group: group,
            badges: controller.badges.value!.inGroup(group),
            earned: controller.groupEarned(group),
            total: controller.groupTotal(group),
            justEarned: justEarned,
            onOpen: controller.openBadge,
          ),
      ],
    );
  }
}

/// The 42 px bar: back, the title and the info entry.
class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: Get.back<void>),
          const SizedBox(width: TdSize.sp10),
          Expanded(
            child: Text(
              BadgesCopy.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          // OpenPencil draws the info entry; this row has no info sheet, so it is
          // drawn without an action rather than inventing one.
          const TdIconButton(icon: TdIcons.info, iconSize: 17),
        ],
      ),
    );
  }
}

/// The earned count, its line and the three-key legend.
class _Hero extends StatelessWidget {
  const _Hero({required this.earned, required this.total});

  final int earned;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp4, TdSize.sp4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp14,
        children: [
          Text(
            '$earned',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHero,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              letterSpacing: -4,
              height: 0.9,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: TdSize.sp8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp6,
                children: [
                  Text(
                    BadgesCopy.heroLine(total),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.mut,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  const Row(
                    spacing: TdSize.sp10,
                    children: [
                      _LegendItem(kind: DotKind.good, label: BadgesCopy.earned),
                      _LegendItem(
                        kind: DotKind.pending,
                        label: BadgesCopy.close,
                      ),
                      _LegendItem(
                        kind: DotKind.empty,
                        label: BadgesCopy.locked,
                      ),
                    ],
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

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.kind, required this.label});

  final DotKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp4,
      children: [
        TdDot(kind: kind, size: 10),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 13 / TdSize.fsCaption,
          ),
        ),
      ],
    );
  }
}

/// One group card: its caption, the earned count and its chips.
class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.badges,
    required this.earned,
    required this.total,
    required this.justEarned,
    required this.onOpen,
  });

  final BadgeGroup group;
  final List<Badge> badges;
  final int earned;
  final int total;
  final Set<String> justEarned;
  final void Function(String id) onOpen;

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
          Row(
            children: [
              Text(
                BadgesCopy.groupTitle(group),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 13 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                BadgesCopy.groupCount(earned, total),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp12,
            children: [
              for (final badge in badges)
                _BadgeChip(
                  badge: badge,
                  justEarned: justEarned.contains(badge.id),
                  onTap: () => onOpen(badge.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One 40 px badge chip: earned, close, locked or just earned.
class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.badge,
    required this.justEarned,
    required this.onTap,
  });

  final Badge badge;
  final bool justEarned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = badge.chipState;
    if (justEarned) {
      return _TapTarget(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(TdSize.sp4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.ac, width: 2),
          ),
          child: _Core(
            badge: badge,
            fill: colors.ac,
            size: 32,
            color: colors.onac,
            textSize: TdSize.fsCaption,
          ),
        ),
      );
    }
    final fill = switch (state) {
      BadgeChipState.earned => colors.dg,
      BadgeChipState.close || BadgeChipState.locked => null,
    };
    final content = switch (state) {
      BadgeChipState.earned => colors.bg,
      BadgeChipState.close => colors.mut,
      BadgeChipState.locked => colors.dim,
    };
    return _TapTarget(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: CustomPaint(
          painter: _ChipRingPainter(
            track: state == BadgeChipState.earned ? null : colors.dl,
            progress: state == BadgeChipState.close ? colors.acx : null,
            fraction: state == BadgeChipState.close
                ? _fraction(badge.have, badge.need)
                : 0,
          ),
          child: Center(
            child: _Core(
              badge: badge,
              fill: fill,
              size: 40,
              color: content,
              textSize: TdSize.fsCaption,
            ),
          ),
        ),
      ),
    );
  }
}

class _TapTarget extends StatelessWidget {
  const _TapTarget({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: child,
  );
}

/// What sits in the middle of a chip: the served icon or its label text.
class _Core extends StatelessWidget {
  const _Core({
    required this.badge,
    required this.fill,
    required this.size,
    required this.color,
    required this.textSize,
  });

  final Badge badge;
  final Color? fill;
  final double size;
  final Color color;
  final double textSize;

  @override
  Widget build(BuildContext context) {
    final label = badge.label;
    final content = label == null
        ? Icon(badgeIcon(badge.icon), size: 17, color: color)
        : Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: textSize,
              fontWeight: TdWeight.fwBold,
              color: color,
              letterSpacing: -0.5,
              height: (textSize + 2) / textSize,
            ),
          );
    if (fill == null) return content;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
      alignment: Alignment.center,
      child: content,
    );
  }
}

double _fraction(int? have, int? need) {
  if (have == null || need == null || need <= 0) return 0;
  return (have / need).clamp(0, 1).toDouble();
}

/// The chip's ring: a track and, for a started badge, its progress arc.
class _ChipRingPainter extends CustomPainter {
  const _ChipRingPainter({
    required this.track,
    required this.progress,
    required this.fraction,
  });

  final Color? track;
  final Color? progress;
  final double fraction;

  static const double _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(_stroke / 2);
    if (track != null) {
      canvas.drawArc(
        inset,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..color = track!,
      );
    }
    if (progress != null && fraction > 0) {
      canvas.drawArc(
        inset,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.butt
          ..color = progress!,
      );
    }
  }

  @override
  bool shouldRepaint(_ChipRingPainter old) =>
      old.track != track ||
      old.progress != progress ||
      old.fraction != fraction;
}

/// The badge sheet: the badge tile, its group, name, how line and earned
/// state, with Done below.
class _BadgeSheet extends StatelessWidget {
  const _BadgeSheet({required this.badge, required this.onClose});

  final Badge badge;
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
                      _SheetTile(badge: badge),
                      if (badge.group != null)
                        Text(
                          BadgesCopy.groupTitle(badge.group!),
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwMedium,
                            color: colors.mut,
                            letterSpacing: TdSize.lsCaps,
                            height: 13 / TdSize.fsCaption,
                          ),
                        ),
                      Text(
                        badge.name ?? badge.id,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsHand,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          letterSpacing: -0.5,
                          height: 28 / TdSize.fsHand,
                        ),
                      ),
                      if (badge.how != null)
                        Text(
                          badge.how!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsBody,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 18 / TdSize.fsBody,
                          ),
                        ),
                      if (badge.isEarned) ...[
                        if (badge.measuredBy != null)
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
                                badge.measuredBy!,
                                style: TextStyle(
                                  fontFamily: TdFont.fontSans,
                                  fontSize: TdSize.fsLabel,
                                  fontWeight: TdWeight.fwRegular,
                                  color: colors.mut,
                                  height: 17 / TdSize.fsLabel,
                                ),
                              ),
                            ],
                          ),
                        _EarnedPill(earnedAt: badge.earnedAt!),
                      ] else ...[
                        _ProgressDots(badge: badge),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: TdSize.sp6,
                          children: [
                            Icon(
                              TdIcons.circleDashed,
                              size: 16,
                              color: colors.acx,
                            ),
                            Text(
                              BadgesCopy.notEarned(badge.have, badge.need),
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsLabel,
                                fontWeight: TdWeight.fwRegular,
                                color: colors.mut,
                                height: 17 / TdSize.fsLabel,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                TdButton(label: BadgesCopy.done, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The 88 px badge tile at the top of its sheet.
class _SheetTile extends StatelessWidget {
  const _SheetTile({required this.badge});

  final Badge badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final content = badge.label == null
        ? Icon(
            badgeIcon(badge.icon),
            size: 37,
            color: badge.isEarned ? colors.bg : colors.mut,
          )
        : Text(
            badge.label!,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwBold,
              color: badge.isEarned ? colors.bg : colors.mut,
              letterSpacing: -0.5,
              height: 28 / TdSize.fsHand,
            ),
          );
    if (badge.isEarned) {
      return Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(shape: BoxShape.circle, color: colors.dg),
        alignment: Alignment.center,
        child: content,
      );
    }
    return SizedBox(
      width: 88,
      height: 88,
      child: CustomPaint(
        painter: _ChipRingPainter(
          track: colors.dl,
          progress: (badge.have ?? 0) > 0 ? colors.acx : null,
          fraction: _fraction(badge.have, badge.need),
        ),
        child: Center(child: content),
      ),
    );
  }
}

/// The `Earned 12 Nov` pill of a badge that is earned.
class _EarnedPill extends StatelessWidget {
  const _EarnedPill({required this.earnedAt});

  final DateTime earnedAt;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final day = GoalsAndBestsCopy.bestDay(dayKeyFor(istWallClock(earnedAt)));
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Text(
        'Earned $day',
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsSm,
          fontWeight: TdWeight.fwBold,
          color: colors.onac,
          height: 15 / TdSize.fsSm,
        ),
      ),
    );
  }
}

/// The ten dots under a badge that is not earned: filled, one pending, rest
/// empty.
class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.badge});

  final Badge badge;

  @override
  Widget build(BuildContext context) {
    final fraction = _fraction(badge.have, badge.need);
    final filled = (fraction * 10).floor();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < 10; index++)
          TdDot(
            kind: index < filled
                ? DotKind.good
                : (index == filled ? DotKind.pending : DotKind.empty),
            size: 18,
          ),
      ],
    );
  }
}

/// The loading skeletons: the hero and the three group cards.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp4,
            TdSize.sp4,
            TdSize.sp4,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp14,
            children: [
              bar(64, 84),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [bar(110, 12), bar(160, 8)],
                  ),
                ),
              ),
            ],
          ),
        ),
        _LoadingGroup(
          caption: BadgesCopy.groupTitle(BadgeGroup.firsts),
          rows: const [6, 6],
        ),
        _LoadingGroup(
          caption: BadgesCopy.groupTitle(BadgeGroup.milestones),
          rows: const [6, 2],
        ),
        _LoadingGroup(
          caption: BadgesCopy.groupTitle(BadgeGroup.streaks),
          rows: const [4],
        ),
      ],
    );
  }
}

class _LoadingGroup extends StatelessWidget {
  const _LoadingGroup({required this.caption, required this.rows});

  final String caption;
  final List<int> rows;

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
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
              height: 13 / TdSize.fsCaption,
            ),
          ),
          for (final count in rows)
            Wrap(
              spacing: TdSize.sp8,
              runSpacing: TdSize.sp12,
              children: [
                for (var index = 0; index < count; index++)
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.dl,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The failed card, its Try again button and the ghost card below.
class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget ghost(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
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
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                  child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
                ),
              ),
              Text(
                BadgesCopy.failedTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwSemibold,
                  color: colors.ink,
                  height: 30 / TdSize.fsHand,
                ),
              ),
              Text(
                BadgesCopy.failedBody,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              TdButton(
                label: BadgesCopy.tryAgain,
                icon: TdIcons.refreshCw,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp18,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [ghost(80, 10), ghost(220, 34), ghost(150, 10)],
          ),
        ),
      ],
    );
  }
}
