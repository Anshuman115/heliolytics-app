// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/app/modules/today/views/your_week_day_by_day.dart';
import 'package:heliolytics/app/modules/today/views/your_week_dots.dart';
import 'package:heliolytics/app/modules/today/views/your_week_story.dart';

/// Today › Your week story and day by day pages, with the OpenPencil loading and
/// failed frames.
class YourWeekView extends StatelessWidget {
  const YourWeekView({super.key});

  YourWeekController get controller =>
      Get.find<YourWeekController>(tag: YourWeekBinding.tag);

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final status = controller.status.value;
      final dayByDay = controller.page.value == YourWeekPage.dayByDay;
      final Widget body;
      if (status == LoadStatus.loading) {
        body = _LoadingBody(controller: controller);
      } else if (status == LoadStatus.failed ||
          status == LoadStatus.notConfigured) {
        body = _FailedBody(controller: controller);
      } else if (dayByDay) {
        body = YourWeekDayByDay(controller: controller);
      } else {
        body = YourWeekStory(controller: controller);
      }
      return PopScope(
        canPop: !dayByDay,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.back();
        },
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BackBar(
                title: dayByDay ? YourWeekCopy.dayByDay : YourWeekCopy.title,
                share: !dayByDay,
                onBack: dayByDay ? controller.back : () => Get.back<void>(),
              ),
              const SizedBox(height: TdSize.sp10),
              body,
            ],
          ),
        ),
      );
    });
  }
}

/// The 42 px bar: the back button, the page title and the story's share
/// action.
class _BackBar extends StatelessWidget {
  const _BackBar({
    required this.title,
    required this.share,
    required this.onBack,
  });

  final String title;
  final bool share;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp2),
      child: SizedBox(
        height: TdSize.sp40 + TdSize.sp2,
        child: Row(
          spacing: TdSize.sp10,
          children: [
            TdIconButton(icon: TdIcons.chevronLeft, onPressed: onBack),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: todaySans(
                  size: TdSize.fsTitle,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ),
            if (share)
              TdIconButton(icon: TdIcons.share2, onPressed: () {})
            else
              const SizedBox(width: TdSize.sp40 + TdSize.sp2),
          ],
        ),
      ),
    );
  }
}

/// The loading page: the story's three cards drawn as well bars.
class _LoadingBody extends StatelessWidget {
  const _LoadingBody({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        _LoadingHero(controller: controller),
        const _LoadingCard(
          height: _numbersHeight,
          gap: TdSize.sp5,
          caption: YourWeekCopy.weekInNumbers,
          bars: [(_tileWidth, _tileHeight)],
        ),
        const _LoadingCard(
          height: _comparedHeight,
          gap: TdSize.sp10,
          caption: YourWeekCopy.againstLastWeek,
          bars: [
            (TdSize.sp64 + TdSize.sp40 + TdSize.sp40 + TdSize.sp6, _barHeight),
            (TdSize.sp64 + TdSize.sp64 + TdSize.sp40 + TdSize.sp22, _barHeight),
            (TdSize.sp64 + TdSize.sp64 + TdSize.sp2, _barHeight),
          ],
        ),
      ],
    );
  }
}

/// The loading hero's height in OpenPencil's frame.
const double _loadingHeroHeight = 247;

/// The loading week in numbers card's height.
const double _numbersHeight = 82;

/// The loading compared card's height.
const double _comparedHeight = 93;

/// The skeleton value bar's size.
const double _skeletonValueWidth = 150;
const double _skeletonValueHeight = 46;

/// The skeleton foot bar's size.
const double _skeletonFootWidth = 110;
const double _skeletonFootHeight = 10;

/// The compared card's skeleton bar height.
const double _barHeight = 10;

/// The loading hero's foot height.
const double _footHeight = 30;

/// The skeleton tile's width and height.
const double _tileWidth = 96;
const double _tileHeight = 44;

class _LoadingHero extends StatelessWidget {
  const _LoadingHero({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: _loadingHeroHeight,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp10,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(YourWeekCopy.stepsADay),
              Text(
                YourWeekCopy.weekRange(
                  controller.weekStart,
                  controller.weekEnd,
                ),
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwBold,
                  color: td.mut,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: _skeletonValueHeight,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: _skeletonValueWidth,
              height: _skeletonValueHeight,
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
            ),
          ),
        ),
        const SizedBox(
          height: WeekDotColumns.height,
          child: WeekDotColumns(counts: [7, 7, 7, 7, 7, 7, 7], skeleton: true),
        ),
        SizedBox(
          height: _footHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: _skeletonFootWidth,
                height: _skeletonFootHeight,
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
              const TdHandNote(
                YourWeekCopy.loading,
                size: TdHandNoteSize.compact,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A loading card: its caption and one well bar per skeleton line.
class _LoadingCard extends StatelessWidget {
  const _LoadingCard({
    required this.height,
    required this.gap,
    required this.caption,
    required this.bars,
  });

  final double height;
  final double gap;
  final String caption;
  final List<(double, double)> bars;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: gap,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(children: [TodayCaption(caption)]),
        ),
        if (bars.length == 1)
          Row(
            spacing: TdSize.sp6,
            children: [
              for (var index = 0; index < 3; index++)
                Expanded(
                  child: Container(
                    height: bars.first.$2,
                    decoration: BoxDecoration(
                      color: td.well,
                      borderRadius: BorderRadius.circular(TdSize.rLg),
                    ),
                  ),
                ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              for (final (width, barHeight) in bars)
                Container(
                  width: width,
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// The failed page: the retry card over the week that last loaded.
class _FailedBody extends StatelessWidget {
  const _FailedBody({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final saved = controller.savedWeek.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        _FailedCard(onRetry: controller.retry),
        if (saved != null)
          _SavedWeekCard(
            steps: [
              for (final day in saved.days)
                YourWeekController.dotsFor(day.steps),
            ],
            range: YourWeekCopy.weekRange(
              saved.weekStart,
              shiftDayKey(saved.weekStart, YourWeekController.weekDays - 1),
            ),
            stepsPerDay: controller.savedWeekStepsPerDay,
          ),
      ],
    );
  }
}

class _FailedCard extends StatelessWidget {
  const _FailedCard({required this.onRetry});

  /// The 44 px cloud tile.
  static const double _tile = 44;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.all(TdSize.sp18),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          Container(
            width: _tile,
            height: _tile,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.cloudOff, size: TdSize.sp22, color: td.onac),
          ),
          Text(
            YourWeekCopy.failedTitle,
            style: todaySans(
              size: TdSize.fsH3,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Text(
            YourWeekCopy.failedSubtitle,
            style: todaySans(size: TdSize.fsSm, color: td.mut),
          ),
          TdButton(
            label: YourWeekCopy.retry,
            icon: TdIcons.refreshCw,
            height: TdSize.sp40 + TdSize.sp6,
            radius: TdSize.rXl,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// The week that last loaded, drawn as dots when the new one fails.
class _SavedWeekCard extends StatelessWidget {
  const _SavedWeekCard({
    required this.steps,
    required this.range,
    required this.stepsPerDay,
  });

  /// The card's height in OpenPencil's frame.
  static const double _height = 157;

  final List<int> steps;
  final String range;
  final int? stepsPerDay;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final average = stepsPerDay;
    return TodayCard(
      height: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp8,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(YourWeekCopy.lastSavedWeek),
              Text(
                range,
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
            ],
          ),
        ),
        SizedBox(
          height: WeekDotColumns.height,
          child: WeekDotColumns(counts: steps),
        ),
        Text(
          average == null
              ? YourWeekCopy.noDaysRecorded
              : YourWeekCopy.savedStepsADay(average),
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
      ],
    );
  }
}
