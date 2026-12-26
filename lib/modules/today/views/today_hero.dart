// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/dot_grid.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/value_fade.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The recovery card's variants: the scored hero, the missing score, the empty
/// day and the loading skeleton.
enum TodayHeroMode { score, noScore, empty, loading, stale, pastDay }

/// The recovery hero: the score and its verdict, the day dots, the legend and
/// the day's hand note.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.controller,
    this.mode = TodayHeroMode.score,
    this.onTap,
  });

  final TodayController controller;
  final TodayHeroMode mode;

  /// Opens the recovery page. The foot stays outside the tap.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final note = switch (mode) {
      TodayHeroMode.score ||
      TodayHeroMode.noScore ||
      TodayHeroMode.pastDay => controller.note,
      TodayHeroMode.empty => TodayCopy.noDataNote,
      TodayHeroMode.loading => TodayCopy.syncing,
      // The chip and the head already say how old the day is.
      TodayHeroMode.stale => null,
    };
    const gap = TdSize.sp6;
    final sections = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        TodayHead(
          minHeight: TdSize.sp22,
          children: [
            const TodayCaption(TodayCopy.recovery),
            _headRight(context),
          ],
        ),
        switch (mode) {
          TodayHeroMode.loading => const _ValueSkeleton(),
          TodayHeroMode.noScore ||
          TodayHeroMode.empty => _placeholderValue(context),
          _ => _value(context),
        },
        switch (mode) {
          TodayHeroMode.loading => const _DotsSkeleton(),
          TodayHeroMode.empty => const TodayEmptyDots(),
          _ => _dots(context),
        },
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
          TdTap(
            onTap: tap,
            child: sections,
          ),
        TodayHead(
          minHeight: TdSize.sp20 + TdSize.sp10,
          children: [
            const _Legend(),
            if (note != null) TdHandNote(note, size: TdHandNoteSize.compact),
          ],
        ),
      ],
    );
  }

  /// The right end of the head row: the day the card shows or the number of
  /// signals behind the score. A past day leaves it empty: the top bar names
  /// the day and holds the way back to today.
  Widget _headRight(BuildContext context) {
    final td = context.td;
    if (mode == TodayHeroMode.pastDay) return const SizedBox.shrink();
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
    final score = controller.readiness;
    final verdict = controller.verdict;
    final stale = mode == TodayHeroMode.stale;
    final value = score == null ? TodayCopy.dash : '$score';
    return _valueRow(
      // OpenPencil gives the 64 px number a 0.9 line box, so the glyphs sit on the
      // row's bottom edge without being scaled.
      ValueFade(
        entity: controller.displayedDayKey,
        value: value,
        child: TdBigNumber(
          value: value,
          fit: true,
          style: todaySans(
            size: TdSize.fsDisplaySm,
            weight: TdWeight.fwBold,
            color: stale ? td.dim : td.ink,
            letterSpacing: -2.4,
            height: 0.9,
          ),
        ),
      ),
      stale
          ? _chip(context, TodayCopy.stale)
          : verdict == null
          ? null
          : TdVerdict(icon: _verdictIcon(verdict), label: verdict.label),
    );
  }

  /// The value and what it means on one bottom line; the second goes under the
  /// first when they do not fit side by side.
  Widget _valueRow(Widget value, Widget? answer) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.end,
    spacing: TdSize.sp8,
    runSpacing: TdSize.sp6,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TdSize.sp64),
        child: Align(
          alignment: Alignment.bottomLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: value,
        ),
      ),
      ?answer,
    ],
  );

  /// The withheld score's value row: the placeholder dashes sit on the row's
  /// bottom edge beside the chip that says why.
  Widget _placeholderValue(BuildContext context) {
    return _valueRow(
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp5,
        children: [
          for (var index = 0; index < 7; index++)
            const TdSkeleton(
              width: TdSize.sp20,
              height: TdSize.sp7,
              radius: TdSize.rPill,
              tone: SkeletonTone.dl,
            ),
        ],
      ),
      mode == TodayHeroMode.noScore ? _chip(context, TodayCopy.noScore) : null,
    );
  }

  /// The Stale and No score chips: `well` fill, `fs-xs` bold.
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
    return DotGrid(
      count: dots.length,
      dot: (index) => _dot(
        context,
        dots,
        index,
        stale,
        shiftDayKey(end, index - (dots.length - 1)),
      ),
    );
  }

  Widget _dot(
    BuildContext context,
    List<ReadinessBand?> dots,
    int index,
    bool stale,
    String dayKey,
  ) {
    final future = controller.isFutureDay(dayKey);
    final shown = index == dots.length - 1;
    final dot = shown
        ? TdDot(kind: stale ? DotKind.pending : DotKind.today)
        : TdDot(
            kind: stale
                ? _staleDotKind(dots[index])
                : _dotKind(dots[index]),
          );
    return GestureDetector(
      onLongPress: future
          ? null
          : () {
              unawaited(Feedback.forLongPress(context));
              controller.openCalendar();
            },
      child: TdTap(
        label: TodayCopy.spokenDot(
          formatDayLabel(dayKey),
          dots[index],
          score: shown ? controller.readiness : null,
        ),
        onTap: future ? null : () => Get.toNamed<void>(Routes.day(dayKey)),
        child: dot,
      ),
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
    return Wrap(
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
    mainAxisSize: MainAxisSize.min,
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
    return SizedBox(
      height: TdSize.sp64,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp6,
          children: [bar(116, TdSize.sp40 + TdSize.sp2), bar(74, TdSize.sp9)],
        ),
      ),
    );
  }
}

class _DotsSkeleton extends StatelessWidget {
  const _DotsSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return DotGrid(
      dot: (_) => Container(
        width: TdSize.sp20,
        height: TdSize.sp20,
        decoration: BoxDecoration(color: td.well, shape: BoxShape.circle),
      ),
    );
  }
}
