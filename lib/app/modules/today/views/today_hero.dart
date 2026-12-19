// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The recovery card's variants: the scored hero, the baseline in progress,
/// the withheld score, the empty day and the loading skeleton.
enum TodayHeroMode { score, learning, noScore, empty, loading, stale, pastDay }

/// The recovery hero: the score and its verdict, the day dots, the legend and
/// the day's hand note.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.controller,
    this.mode = TodayHeroMode.score,
    this.showTag = true,
    this.onTap,
  });

  final TodayController controller;
  final TodayHeroMode mode;

  /// Draws the `+ tag` entry in the foot. The sheet and dialog frames leave
  /// it out.
  final bool showTag;

  /// Opens the recovery page. The foot stays outside the tap: its entries are
  /// their own targets.
  final VoidCallback? onTap;

  bool get _learning => mode == TodayHeroMode.learning;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final note = switch (mode) {
      TodayHeroMode.score => controller.note,
      TodayHeroMode.learning => TodayCopy.learningNote,
      TodayHeroMode.noScore => TodayCopy.noScoreNote,
      TodayHeroMode.empty => TodayCopy.noDataNote,
      TodayHeroMode.loading => TodayCopy.syncing,
      TodayHeroMode.stale => TodayCopy.staleNote,
      TodayHeroMode.pastDay => controller.displayedShortDay,
    };
    final gap = _learning ? TdSize.sp7 : TdSize.sp6;
    final sections = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.recovery),
              _headRight(context),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp64,
          child: switch (mode) {
            TodayHeroMode.loading => const _ValueSkeleton(),
            TodayHeroMode.noScore => _placeholderValue(context),
            TodayHeroMode.empty => _placeholderValue(context),
            _ => _value(context),
          },
        ),
        SizedBox(
          height: _learning ? TdSize.sp16 : TdSize.sp64 + TdSize.sp12,
          child: switch (mode) {
            TodayHeroMode.loading => const _DotsSkeleton(),
            TodayHeroMode.learning => _nights(context),
            TodayHeroMode.noScore => _dots(context),
            TodayHeroMode.empty => const TodayEmptyDots(),
            _ => _dots(context),
          },
        ),
      ],
    );
    final tap = onTap;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: gap,
      children: [
        if (tap == null)
          sections
        else
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: sections,
          ),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (_learning)
                Text(
                  TodayCopy.baselineNightsLine(controller.calibrationTarget),
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                )
              else
                const _Legend(),
              if (note != null)
                Flexible(child: TdHandNote(note, size: TdHandNoteSize.compact)),
              if (showTag)
                const TdPill(label: TodayCopy.tag, tone: PillTone.well),
            ],
          ),
        ),
      ],
    );
  }

  /// The right end of the head row: the baseline count, the way back to
  /// today, the day the card shows or the number of signals behind the score.
  Widget _headRight(BuildContext context) {
    final td = context.td;
    if (_learning) {
      return Text(
        TodayCopy.baselineOf(
          controller.calibrationNights,
          controller.calibrationTarget,
        ),
        style: todaySans(
          size: TdSize.fsXs,
          weight: TdWeight.fwMedium,
          color: td.mut,
        ),
      );
    }
    if (mode == TodayHeroMode.pastDay) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.goToToday,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp3,
            horizontal: TdSize.sp9,
          ),
          decoration: BoxDecoration(
            color: td.well,
            borderRadius: BorderRadius.circular(TdSize.rPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp4,
            children: [
              Text(
                TodayCopy.today,
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              Icon(TdIcons.arrowUpRight, size: TdSize.sp11, color: td.acx),
            ],
          ),
        ),
      );
    }
    final String label;
    if (mode == TodayHeroMode.stale) {
      label = controller.displayedShortDay;
    } else if (controller.isTodaySelected) {
      label = controller.missingVitalCount > 0
          ? TodayCopy.signals(controller.signalsCount)
          : TodayCopy.today;
    } else {
      label = controller.displayedShortDay;
    }
    return Text(
      label,
      style: todaySans(
        size: TdSize.fsXs,
        weight: TdWeight.fwMedium,
        color: td.mut,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _value(BuildContext context) {
    final td = context.td;
    if (_learning) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            TodayCopy.learning,
            style: todaySans(
              size: TdSize.fsDisplayXs,
              weight: TdWeight.fwBold,
              color: td.ink,
              letterSpacing: -1.6,
              height: 0.95,
            ),
          ),
          _chip(context, TodayCopy.calibrating),
        ],
      );
    }
    final score = controller.readiness;
    final verdict = controller.verdict;
    final stale = mode == TodayHeroMode.stale;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // OpenPencil gives the 64 px number a 0.9 line box, so the glyphs sit on the
        // row's bottom edge without being scaled.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: TdBigNumber(
              value: score == null ? TodayCopy.dash : '$score',
              style: todaySans(
                size: TdSize.fsDisplaySm,
                weight: TdWeight.fwBold,
                color: stale ? td.dim : td.ink,
                letterSpacing: -2.4,
                height: 0.9,
              ),
            ),
          ),
        ),
        if (stale)
          _chip(context, TodayCopy.stale)
        else if (verdict != null)
          TdVerdict(icon: _verdictIcon(verdict), label: verdict.label),
      ],
    );
  }

  /// The withheld score's value row: the placeholder dashes sit on the row's
  /// bottom edge beside the chip that says why.
  Widget _placeholderValue(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          spacing: TdSize.sp5,
          children: [
            for (var index = 0; index < 7; index++)
              const TdSkeleton(width: TdSize.sp20, height: TdSize.sp7, radius: TdSize.rPill, tone: SkeletonTone.dl),
          ],
        ),
        if (mode == TodayHeroMode.noScore)
          _chip(context, TodayCopy.noScore)
        else
          const SizedBox.shrink(),
      ],
    );
  }

  /// The Calibrating and No score chips: `well` fill, `fs-xs` bold.
  Widget _chip(BuildContext context, String label) => Container(
    padding: const EdgeInsets.symmetric(
      vertical: TdSize.sp3,
      horizontal: TdSize.sp8,
    ),
    decoration: BoxDecoration(
      color: context.td.well,
      borderRadius: BorderRadius.circular(TdSize.rPill),
    ),
    child: Text(
      label,
      style: todaySans(
        size: TdSize.fsXs,
        weight: TdWeight.fwBold,
        color: context.td.ink,
      ),
    ),
  );

  /// The 14 nights of the baseline: filled nights accent, pending nights a
  /// hollow ring.
  Widget _nights(BuildContext context) {
    final td = context.td;
    final learned = controller.calibrationNights;
    return Row(
      spacing: TdSize.sp5,
      children: [
        for (var index = 0; index < controller.calibrationTarget; index++)
          Container(
            width: TdSize.sp13,
            height: TdSize.sp13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: index < learned ? td.ac : null,
              border: index < learned
                  ? null
                  : Border.all(
                      color: td.df,
                      width: TdSize.rHair,
                      strokeAlign: BorderSide.strokeAlignCenter,
                    ),
            ),
          ),
      ],
    );
  }

  static IconData _verdictIcon(Verdict verdict) => switch (verdict) {
    Verdict.push => TdIcons.arrowUpRight,
    Verdict.train => TdIcons.arrowUpRight,
    Verdict.easy => TdIcons.arrowDownRight,
    Verdict.rest => TdIcons.moon,
  };

  Widget _dots(BuildContext context) {
    final dots = controller.dots;
    final end = controller.displayedDayKey;
    final stale = mode == TodayHeroMode.stale;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var column = 0; column < 10; column++)
                if (row * 10 + column < dots.length)
                  _dot(
                    dots,
                    row * 10 + column,
                    stale,
                    shiftDayKey(
                      end,
                      row * 10 + column - (dots.length - 1),
                    ),
                  ),
            ],
          ),
      ],
    );
  }

  Widget _dot(
    List<ReadinessBand?> dots,
    int index,
    bool stale,
    String dayKey,
  ) {
    final future = controller.isFutureDay(dayKey);
    final dot = index == dots.length - 1
        ? TdDot(kind: stale ? DotKind.pending : DotKind.today)
        : TdDot(
            kind: stale
                ? _staleDotKind(dots[index])
                : _dotKind(dots[index]),
          );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: future ? null : () => Get.toNamed<void>(Routes.day(dayKey)),
      onLongPress: future ? null : controller.openCalendar,
      child: dot,
    );
  }

  /// The stale grid keeps the day shapes but drains their colour.
  static DotKind _staleDotKind(ReadinessBand? band) =>
      band == null ? DotKind.empty : DotKind.low;

  static DotKind _dotKind(ReadinessBand? band) => switch (band) {
    ReadinessBand.good => DotKind.good,
    ReadinessBand.fair => DotKind.fair,
    ReadinessBand.low => DotKind.low,
    null => DotKind.empty,
  };
}

/// The legend under the dots: the three band keys and their words.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        _item(context, color: td.dg, label: TodayCopy.good),
        _item(context, border: td.df, label: TodayCopy.fair),
        _item(context, color: td.dl, label: TodayCopy.low),
      ],
    );
  }

  Widget _item(
    BuildContext context, {
    required String label,
    Color? color,
    Color? border,
  }) => Row(
    spacing: TdSize.sp5,
    children: [
      Container(
        width: TdSize.sp10,
        height: TdSize.sp10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: border == null
              ? null
              : Border.all(
                  color: border,
                  width: TdSize.sp2,
                  strokeAlign: BorderSide.strokeAlignCenter,
                ),
        ),
      ),
      Text(
        label,
        style: todaySans(size: TdSize.fsSm, color: context.td.mut),
      ),
    ],
  );
}

class _ValueSkeleton extends StatelessWidget {
  const _ValueSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [bar(116, TdSize.sp40 + TdSize.sp2), bar(74, TdSize.sp9)],
      ),
    );
  }
}

class _DotsSkeleton extends StatelessWidget {
  const _DotsSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var column = 0; column < 10; column++)
                Container(
                  width: TdSize.sp20,
                  height: TdSize.sp20,
                  decoration: BoxDecoration(
                    color: td.well,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
