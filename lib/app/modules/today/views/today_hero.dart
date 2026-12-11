// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The recovery hero: the score and its verdict, the 30-day dots, the legend
/// and the day's hand note.
class TodayHero extends StatelessWidget {
  const TodayHero({super.key, required this.controller, this.loading = false});

  final TodayController controller;

  /// Draws the skeleton value and dots of the loading frame.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final note = loading ? TodayCopy.syncing : controller.note;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.recovery),
              Text(
                controller.isTodaySelected
                    ? TodayCopy.today
                    : controller.displayedShortDay,
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp64,
          child: loading ? const _ValueSkeleton() : _value(context),
        ),
        SizedBox(
          height: TdSize.sp64 + TdSize.sp12,
          child: loading ? const _DotsSkeleton() : _dots(context),
        ),
        SizedBox(
          height: TdSize.sp20 + TdSize.sp10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _Legend(),
              if (note != null)
                Flexible(child: TdHandNote(note, size: TdHandNoteSize.compact)),
              const TdPill(label: TodayCopy.tag, tone: PillTone.well),
            ],
          ),
        ),
      ],
    );
  }

  Widget _value(BuildContext context) {
    final td = context.td;
    final score = controller.readiness;
    final verdict = controller.verdict;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Pen gives the 64 px number a 0.9 line box, so the glyphs sit on the
        // row's bottom edge without being scaled.
        Text(
          score == null ? TodayCopy.dash : '$score',
          style: todaySans(
            size: TdSize.fsDisplaySm,
            weight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -2.4,
            height: 0.9,
          ),
        ),
        if (verdict != null)
          TdVerdict(icon: _verdictIcon(verdict), label: verdict.label),
      ],
    );
  }

  static IconData _verdictIcon(Verdict verdict) => switch (verdict) {
    Verdict.push => TdIcons.arrowUpRight,
    Verdict.train => TdIcons.dumbbell,
    Verdict.easy => TdIcons.arrowDownRight,
    Verdict.rest => TdIcons.moon,
  };

  Widget _dots(BuildContext context) {
    // The 28 days before the selected day plus the selected day's dot, laid
    // out 10 per row.
    final dots = controller.dots
        .skip(1)
        .take(TodayController.dotCount - 2)
        .toList(growable: false);
    final today = dots.length;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var column = 0; column < 10; column++)
                if (row * 10 + column <= today)
                  if (row * 10 + column == today)
                    const TdDot(kind: DotKind.today)
                  else
                    TdDot(kind: _dotKind(dots[row * 10 + column])),
            ],
          ),
      ],
    );
  }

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
