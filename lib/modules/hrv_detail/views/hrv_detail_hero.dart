// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tabular_figures.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_chart.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_copy.dart';

/// The night's card: the caption, the reading with its band chip, the line and
/// the axis under it.
class HrvHeroCard extends StatelessWidget {
  const HrvHeroCard({super.key, required this.controller});

  final HrvDetailController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    return Opacity(
      opacity: state == HrvDetailPageState.failed ? 0.8 : 1,
      child: TdCard(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp20,
          vertical: TdSize.sp16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp6,
          children: [
            _row(context, state),
            switch (state) {
              HrvDetailPageState.loading => const _ChartSkeleton(),
              HrvDetailPageState.failed => const HrvMissingChart(
                icon: TdIcons.cloudOff,
                label: HrvDetailCopy.notLoaded,
              ),
              HrvDetailPageState.noReading => const HrvMissingChart(
                icon: TdIcons.moonStar,
                label: HrvDetailCopy.noReadingThisNight,
              ),
              _ => HrvLineChart(
                key: HrvLineChart.viewKey,
                controller: controller,
              ),
            },
            _axis(context),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, HrvDetailPageState state) {
    final colors = context.td;
    final loading = state == HrvDetailPageState.loading;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.start,
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp6,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            Text(
              _caption(),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                letterSpacing: TdSize.lsCaps,
                height: 14 / TdSize.fsCaption,
                fontFeatures: controller.scrubbing ? tdTabularFigures : null,
              ),
            ),
            if (loading)
              Container(
                width: 150,
                height: 44,
                margin: const EdgeInsets.only(top: TdSize.sp2),
                decoration: BoxDecoration(
                  color: colors.dl,
                  borderRadius: BorderRadius.circular(TdSize.rLg),
                ),
              )
            else if (_value() case final value?)
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp6,
                children: [
                  Text(
                    HrvDetailCopy.value(value),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsDisplaySm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: -2.4,
                      height: 0.95,
                      fontFeatures: controller.scrubbing
                          ? tdTabularFigures
                          : null,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: TdSize.sp10),
                    child: Text(
                      HrvDetailCopy.unit,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValue,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.mut,
                        height: 24 / TdSize.fsValue,
                      ),
                    ),
                  ),
                ],
              )
            else
              Container(
                width: 130,
                height: 14,
                margin: const EdgeInsets.symmetric(vertical: TdSize.sp8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                  border: Border.all(color: colors.dim),
                ),
              ),
          ],
        ),
        if (loading)
          Container(
            width: 84,
            height: 34,
            decoration: BoxDecoration(
              color: colors.dl,
              borderRadius: BorderRadius.circular(TdSize.rButton),
            ),
          )
        else
          _chip(context, state),
      ],
    );
  }

  Widget _chip(BuildContext context, HrvDetailPageState state) {
    final colors = context.td;
    final (label, icon) = switch (state) {
      HrvDetailPageState.failed => (HrvDetailCopy.noData, null),
      HrvDetailPageState.noReading => (HrvDetailCopy.noReading, null),
      _ => switch (controller.band) {
        HrvBand.normal => (HrvDetailCopy.inRange, TdIcons.check),
        HrvBand.above => (HrvDetailCopy.above, TdIcons.arrowUpRight),
        HrvBand.low => (HrvDetailCopy.low, TdIcons.arrowDownRight),
        null => (HrvDetailCopy.noReading, null),
      },
    };
    // The short words-only chip OpenPencil draws for a night with no band.
    if (icon == null) {
      return Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp6,
          horizontal: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 15 / TdSize.fsSm,
          ),
        ),
      );
    }
    final accent = controller.band == HrvBand.normal;
    final last = controller.scrubAtEnd.value && controller.scrubbing;
    // OpenPencil draws the end-of-line chip on the quiet well, not on the accent.
    final filled = accent && !last;
    return Container(
      constraints: const BoxConstraints(minHeight: 35),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp13,
      ),
      decoration: BoxDecoration(
        color: filled ? colors.ac : colors.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp6,
        children: [
          Icon(
            last ? TdIcons.flag : icon,
            size: 16,
            color: filled ? colors.onac : colors.ink,
          ),
          Text(
            last ? HrvDetailCopy.last : label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsValue,
              fontWeight: TdWeight.fwBold,
              color: filled ? colors.onac : colors.ink,
              height: TdSize.fsValue / TdSize.fsValue,
            ),
          ),
        ],
      ),
    );
  }

  String _caption() {
    if (controller.scrubbing) {
      if (controller.scrubAtEnd.value) {
        final at = controller.scrubAt;
        if (at != null) return HrvDetailCopy.lastCaption(formatChartTime(at));
      } else if (controller.scrubBucket case final bucket?) {
        return HrvDetailCopy.scrubCaption(
          formatChartTime(bucket.start),
          formatChartTime(bucket.end),
        );
      }
    }
    return HrvDetailCopy.caption(controller.title, today: controller.isToday);
  }

  double? _value() => controller.readingValue;

  Widget _axis(BuildContext context) {
    final colors = context.td;
    // OpenPencil keeps the axis at every state, even before the night arrives.
    final from = controller.chartFrom;
    final to = controller.chartTo;
    final points = controller.chart;
    final drawn = switch (controller.pageState) {
      HrvDetailPageState.loaded || HrvDetailPageState.offline => true,
      _ => false,
    };
    final low = controller.normalLow;
    final high = controller.normalHigh;
    // The line above reads its times and range out; these stay silent.
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _axisText(
                context,
                from == null ? HrvDetailCopy.emDash : formatChartTime(from),
                colors.mut,
              ),
              _axisText(
                context,
                to == null ? HrvDetailCopy.emDash : formatChartTime(to),
                colors.mut,
              ),
            ],
          ),
          if (drawn && points.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: TdSize.sp12,
              runSpacing: TdSize.sp2,
              children: [
                if (HrvLineChart.extremesOf(points) case (
                  final lowest,
                  final highest,
                ))
                  _axisText(
                    context,
                    HrvDetailCopy.lowHigh(lowest, highest),
                    colors.mut,
                  ),
                if (low != null && high != null && high > low)
                  _axisText(
                    context,
                    HrvDetailCopy.usualBand(low, high),
                    colors.mut,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static Widget _axisText(BuildContext context, String text, Color color) =>
      Text(
        text,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwRegular,
          color: color,
          height: 14 / TdSize.fsCaption,
        ),
      );
}

/// The three band tiles under the hero.
class HrvBandTiles extends StatelessWidget {
  const HrvBandTiles({super.key, required this.controller});

  final HrvDetailController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    if (state == HrvDetailPageState.loading) return const _TilesSkeleton();
    final low = controller.normalLow;
    final high = controller.normalHigh;
    final average = controller.sevenNightAvg;
    final vs = controller.vsNormal;
    final tiles = [
      _Tile(
        label: HrvDetailCopy.usual,
        value: low == null || high == null
            ? HrvDetailCopy.dash
            : HrvDetailCopy.edges(low, high),
      ),
      _Tile(
        label: HrvDetailCopy.sevenNightAvg,
        value: average == null ? HrvDetailCopy.dash : '${average.round()}',
      ),
      _Tile(
        label: HrvDetailCopy.vsUsual,
        value: vs == null
            ? HrvDetailCopy.dash
            : HrvDetailCopy.signed(vs.round()),
      ),
    ];
    return Opacity(
      opacity: state == HrvDetailPageState.failed ? 0.8 : 1,
      // A third of the row is too narrow for a word at a large text size.
      child: tdStackedText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: tiles,
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp8,
                children: [for (final tile in tiles) Expanded(child: tile)],
              ),
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp9,
        horizontal: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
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
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 24 / TdSize.fsValue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TilesSkeleton extends StatelessWidget {
  const _TilesSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < 3; index++)
          Expanded(
            child: Container(
              height: 56,
              padding: const EdgeInsets.all(TdSize.sp10),
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp6,
                children: [
                  _bar(colors.dl, 40, 8, TdSize.rXs),
                  _bar(colors.dl, 56, 16, TdSize.rSm),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static Widget _bar(Color color, double width, double height, double radius) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}

class _ChartSkeleton extends StatelessWidget {
  const _ChartSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    // OpenPencil draws 24 bars of the same height set, aligned to the floor.
    const heights = [
      34.0, 100.0, 51.0, 96.0, 67.0, 87.0, 81.0, 75.0, 91.0, 60.0, 98.0, 44.0,
      101.0, 41.0, 99.0, 58.0, 93.0, 73.0, 83.0, 86.0, 69.0, 95.0, 53.0, 100.0,
    ];
    return SizedBox(
      height: HrvLineChart.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp3,
        children: [
          for (final height in heights)
            Expanded(
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
