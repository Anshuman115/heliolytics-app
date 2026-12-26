// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_compact.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';

/// The last 30 days at a glance: the best sleep, the peak recovery and the
/// heaviest load, or the loading, empty and failed frames.
class YouRecordsCard extends StatelessWidget {
  const YouRecordsCard({super.key, required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.recordsStatus.value;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp15,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          _Caption(),
          if (status == LoadStatus.loading)
            const _Loading()
          else if (status != LoadStatus.ready)
            _Error(onRetry: controller.retryFailed)
          else if (!controller.hasRecords)
            const _Empty()
          else
            _Loaded(controller: controller),
        ],
      ),
    );
  }
}

/// The card caption and the window it counts.
class _Caption extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      children: [
        Expanded(
          child: Text(
            YouCopy.records,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              height: TdSize.sp14 / TdSize.fsCaption,
              letterSpacing: TdSize.lsCaps,
              color: colors.mut,
            ),
          ),
        ),
        Text(
          YouCopy.recordWindow,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            height: TdSize.sp13 / TdSize.fsXs,
            color: colors.mut,
          ),
        ),
      ],
    );
  }
}

/// The three record tiles and the active and step totals.
class _Loaded extends StatelessWidget {
  const _Loaded({required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final peakDay = controller.peakRecoveryDay;
    final loadDay = controller.maxLoadDay;
    final tiles = [
      _Tile(
        label: YouCopy.bestSleep,
        value: YouCopy.sleepLength(controller.bestSleepMins),
        caption: YouCopy.sleepScorePercent(controller.bestSleepScore),
      ),
      _Tile(
        label: YouCopy.recovery,
        value: controller.peakRecovery?.toString() ?? YouCopy.empty,
        caption: peakDay == null
            ? YouCopy.empty
            : YouCopy.peakDay(peakDay.dayKey),
      ),
      _Tile(
        label: YouCopy.maxLoad,
        value: YouCopy.load(controller.maxLoad),
        caption: loadDay == null
            ? YouCopy.empty
            : YouCopy.dayMonth(loadDay.dayKey),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        // Three across cuts the words when the text or the phone is not the
        // usual size, so the tiles stack.
        if (youCompact(context))
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: tiles,
          )
        else
          Row(
            spacing: TdSize.sp8,
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                YouCopy.activeDays(
                  controller.activeDays,
                  YouController.recordDays,
                ),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  height: TdSize.sp14 / TdSize.fsCaption,
                  color: colors.mut,
                ),
              ),
            ),
            Text(
              YouCopy.stepsTotal(controller.totalSteps),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                height: TdSize.sp14 / TdSize.fsCaption,
                color: colors.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One record tile: the caption, the number and the day or share behind it.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp1,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsMicro,
                fontWeight: TdWeight.fwBold,
                height: TdSize.sp10 / TdSize.fsMicro,
                letterSpacing: 1.1,
                color: colors.mut,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                height: 19 / TdSize.fsTitle,
                color: colors.ink,
              ),
            ),
            Text(
              caption,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTiny,
                height: TdSize.sp11 / TdSize.fsTiny,
                color: colors.mut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first paint: three skeleton tiles and the loading line.
class _Loading extends StatelessWidget {
  const _Loading();

  static const double _tileHeight = TdSize.sp40 + TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Container(
                  height: _tileHeight,
                  decoration: BoxDecoration(
                    color: colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rLg),
                  ),
                ),
              ),
          ],
        ),
        Row(
          spacing: TdSize.sp7,
          children: [
            for (var i = 0; i < 3; i++) const TdDot(kind: DotKind.pending),
            Expanded(
              child: Text(
                YouCopy.loadingRecords,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  height: TdSize.sp14 / TdSize.fsCaption,
                  color: colors.mut,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The card with too few days to draw: five hollow dots and the advice.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        Row(
          spacing: TdSize.sp5,
          children: [
            for (var i = 0; i < 5; i++) const TdDot(kind: DotKind.empty),
          ],
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp1,
            children: [
              Text(
                YouCopy.noRecords,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  height: 17 / TdSize.fsLabel,
                  color: colors.ink,
                ),
              ),
              Text(
                YouCopy.keepWearing,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  height: TdSize.sp13 / TdSize.fsXs,
                  color: colors.mut,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The card after a failed read: the reason and the retry entry.
class _Error extends StatelessWidget {
  const _Error({required this.onRetry});

  final VoidCallback onRetry;

  static const double _tileSize = TdSize.sp32 + TdSize.sp2;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    // Beside the largest text sizes the pill leaves no room for a long word.
    final stacked = tdStackedText(context);
    final retry = TdPill(
      label: YouCopy.retry,
      tone: PillTone.ink,
      size: PillSize.compact,
      onTap: onRetry,
    );
    return Row(
      spacing: TdSize.sp10,
      children: [
        Container(
          width: _tileSize,
          height: _tileSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rLg),
          ),
          child: Icon(TdIcons.triangleAlert, size: 17, color: colors.acx),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp1,
            children: [
              Text(
                YouCopy.recordsUnavailable,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  height: 17 / TdSize.fsLabel,
                  color: colors.ink,
                ),
              ),
              Text(
                YouCopy.cloudDidNotAnswer,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  height: TdSize.sp13 / TdSize.fsXs,
                  color: colors.mut,
                ),
              ),
              if (stacked)
                Padding(
                  padding: const EdgeInsets.only(top: TdSize.sp8),
                  child: retry,
                ),
            ],
          ),
        ),
        if (!stacked) retry,
      ],
    );
  }
}
