// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_copy.dart';

/// The age scale: the five bands for the user's group and the band the
/// headline falls in. The number is marked only for a strap value; an estimate
/// is a range.
class Vo2MaxScaleCard extends StatelessWidget {
  const Vo2MaxScaleCard({super.key, required this.controller});

  final Vo2MaxController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final bands = controller.bands;
    final selected = controller.bandIndex;
    final day = controller.day;
    final value = day?.source == Vo2MaxOrigin.profile ? null : day?.value;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                day?.scale?.caption ?? '',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: TdSize.lsCaps,
                ),
              ),
              if (value != null)
                Text(
                  Vo2MaxCopy.youLabel(value.round()),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
            ],
          ),
          Row(
            spacing: TdSize.sp3,
            children: [
              for (var index = 0; index < bands.length; index++)
                Expanded(
                  child: Container(
                    height: TdSize.sp10,
                    decoration: BoxDecoration(
                      color: index == selected ? td.ac : td.well,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                      border: index == selected
                          ? Border.all(color: td.ink, width: 1)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          Row(
            spacing: TdSize.sp3,
            children: [
              for (var index = 0; index < bands.length; index++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      bands[index].label ?? '',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: index == selected
                            ? TdWeight.fwBold
                            : TdWeight.fwMedium,
                        color: index == selected ? td.ink : td.mut,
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
}

/// The estimate from the profile with its band, fitness age and resting heart
/// rate. The range is drawn when another number is the headline.
class Vo2MaxProfileCard extends StatelessWidget {
  const Vo2MaxProfileCard({
    super.key,
    required this.profile,
    required this.showRange,
  });

  final Vo2MaxProfile profile;
  final bool showRange;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final quiet = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsSm,
      fontWeight: TdWeight.fwRegular,
      color: td.mut,
    );
    final asOf = profile.asOf;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Text(
            Vo2MaxCopy.profileCaption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          if (showRange) ...[
            if ((profile.low, profile.high) case (final low?, final high?))
              Text(
                Vo2MaxCopy.estimateRange(low, high),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            if (asOf != null) Text(Vo2MaxCopy.asOf(asOf), style: quiet),
          ],
          if (profile.band?.label case final band?)
            _row(context, Vo2MaxCopy.bandLabel, band),
          if (profile.fitnessAge case final age?)
            _row(
              context,
              Vo2MaxCopy.fitnessAgeLabel,
              Vo2MaxCopy.range(age.low, age.high),
            ),
          if (profile.restingHrBpm case final bpm?)
            _row(context, Vo2MaxCopy.restingHrLabel, Vo2MaxCopy.bpm(bpm)),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBody,
            fontWeight: TdWeight.fwBold,
            color: td.ink,
          ),
        ),
      ],
    );
  }
}

/// One point of the value line: its day, its value and whether it is the
/// newest.
class Vo2ChartPoint {
  const Vo2ChartPoint({
    required this.dayKey,
    required this.value,
    required this.isLatest,
  });

  final String dayKey;
  final double value;
  final bool isLatest;
}

/// Seven points across the last 30 days, taken from the daily totals.
List<Vo2ChartPoint> vo2ChartPoints(List<Vo2MaxDayTotal> totals) {
  final filled = [
    for (final day in totals)
      if (day.value != null) day,
  ];
  if (filled.isEmpty) return const [];
  final last = filled.length - 1;
  final points = <Vo2ChartPoint>[];
  for (var index = 0; index < 7; index++) {
    final position = last == 0 ? 0 : (last * index / 6).round();
    final day = filled[position];
    final point = Vo2ChartPoint(
      dayKey: day.dayKey,
      value: day.value!,
      isLatest: position == last,
    );
    if (points.isNotEmpty && points.last.dayKey == point.dayKey) continue;
    points.add(point);
  }
  return points;
}

/// The workouts card: the headline's band behind the line, the workout values
/// along it, the axis and the way into the workouts sheet.
class Vo2MaxChartCard extends StatelessWidget {
  const Vo2MaxChartCard({
    super.key,
    required this.controller,
    required this.onSources,
  });

  final Vo2MaxController controller;
  final VoidCallback onSources;

  static const double _lineHeight = 72;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final totals = controller.totals30;
    final points = vo2ChartPoints(totals);
    final band = controller.day?.band;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          if (controller.hasTrend) ...[
            SizedBox(
              height: _lineHeight,
              width: double.infinity,
              child: CustomPaint(
                painter: _Vo2LinePainter(
                  points: points,
                  bandLow: band?.low,
                  bandHigh: band?.high,
                  lineColor: td.ink,
                  bandColor: td.well,
                  latestColor: td.ac,
                  latestBorder: td.ink,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in _axisLabels(totals))
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                    ),
                  ),
              ],
            ),
          ],
          if (controller.sources.isNotEmpty)
            TdTap(
              onTap: onSources,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: td.line)),
                ),
                child: Row(
                  spacing: TdSize.sp12,
                  children: [
                    Icon(TdIcons.footprints, size: TdSize.sp20, color: td.acx),
                    Expanded(
                      child: Text(
                        Vo2MaxCopy.chartCaption,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwMedium,
                          color: td.ink,
                        ),
                      ),
                    ),
                    Text(
                      Vo2MaxCopy.workoutsCount(controller.sources.length),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                    Icon(
                      TdIcons.chevronRight,
                      size: TdSize.sp16,
                      color: td.mut,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<String> _axisLabels(List<Vo2MaxDayTotal> totals) {
    final middle = totals[totals.length >= 15 ? 14 : totals.length ~/ 2];
    return [
      for (final day in [totals.first, middle, totals.last])
        Vo2MaxCopy.axisLabel(day.dayKey),
    ];
  }
}

class _Vo2LinePainter extends CustomPainter {
  const _Vo2LinePainter({
    required this.points,
    required this.bandLow,
    required this.bandHigh,
    required this.lineColor,
    required this.bandColor,
    required this.latestColor,
    required this.latestBorder,
  });

  final List<Vo2ChartPoint> points;
  final double? bandLow;
  final double? bandHigh;
  final Color lineColor;
  final Color bandColor;
  final Color latestColor;
  final Color latestBorder;

  static const double _bandTop = 24;
  static const double _bandHeight = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final low = bandLow ?? _minValue ?? 0;
    final high = bandHigh ?? _maxValue ?? (low + 1);
    if (high <= low) return;
    if (bandLow != null && bandHigh != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, _bandTop, size.width, _bandHeight),
          const Radius.circular(TdSize.rMd),
        ),
        Paint()..color = bandColor,
      );
    }
    if (points.isEmpty) return;
    final step = points.length == 1 ? 0.0 : size.width / (points.length - 1);
    final offsets = [
      for (var index = 0; index < points.length; index++)
        Offset(
          step * index,
          _bandTop + (high - points[index].value) / (high - low) * _bandHeight,
        ),
    ];
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final offset in offsets.skip(1)) {
      path.lineTo(offset.dx, offset.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var index = 0; index < offsets.length; index++) {
      final latest = points[index].isLatest;
      canvas.drawCircle(
        offsets[index],
        TdSize.sp4,
        Paint()..color = latest ? latestColor : lineColor,
      );
      if (latest) {
        canvas.drawCircle(
          offsets[index],
          TdSize.sp4,
          Paint()
            ..color = latestBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  double? get _minValue =>
      points.isEmpty ? null : points.map((p) => p.value).reduce(_lower);

  double? get _maxValue =>
      points.isEmpty ? null : points.map((p) => p.value).reduce(_higher);

  double _lower(double a, double b) => a < b ? a : b;

  double _higher(double a, double b) => a > b ? a : b;

  @override
  bool shouldRepaint(_Vo2LinePainter old) =>
      old.points != points ||
      old.bandLow != bandLow ||
      old.bandHigh != bandHigh ||
      old.lineColor != lineColor;
}

/// The workouts sheet: the newest strap workouts with a value.
class Vo2MaxSourcesSheet extends StatelessWidget {
  const Vo2MaxSourcesSheet({super.key, required this.controller});

  final Vo2MaxController controller;

  static const double _sheetHeight = 476;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: controller.closeSourceSheet,
          child: ColoredBox(color: context.td.ink.withValues(alpha: 0.45)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(height: _sheetHeight, child: _sheet(context)),
        ),
      ],
    );
  }

  Widget _sheet(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp12,
        TdSize.sp20,
        TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Center(
            child: Container(
              width: TdSize.sp40,
              height: TdSize.sp4,
              decoration: BoxDecoration(
                color: td.line,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Vo2MaxCopy.sourcesTitle,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsNum30,
                      fontWeight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                ),
              ),
              TdTap(
                label: HealthMetricsCopy.close,
                onTap: controller.closeSourceSheet,
                child: Container(
                  width: TdSize.sp32,
                  height: TdSize.sp32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rXl),
                  ),
                  child: Icon(TdIcons.x, size: TdSize.sp16, color: td.ink),
                ),
              ),
            ],
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: controller.sources.length,
              itemBuilder: (context, index) => _sourceRow(
                context,
                controller.sources[index],
                first: index == 0,
              ),
            ),
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              Icon(TdIcons.watch, size: TdSize.sp16, color: td.acx),
              Expanded(
                child: Text(
                  Vo2MaxCopy.workedOutByStrap,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ),
            ],
          ),
          TdTap(
            onTap: controller.closeSourceSheet,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.check, size: 18, color: td.onac),
                  Text(
                    Vo2MaxCopy.gotIt,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceRow(
    BuildContext context,
    Vo2MaxSource source, {
    required bool first,
  }) {
    final td = context.td;
    final walking = source.sportName?.toLowerCase().contains('walk') ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: td.line)),
            ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(
            walking ? TdIcons.route : TdIcons.footprints,
            size: TdSize.sp20,
            color: td.acx,
          ),
          Expanded(
            child: Text(
              Vo2MaxCopy.sourceRow(source.sportName, source.dayKey),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: td.ink,
              ),
            ),
          ),
          Text(
            Vo2MaxCopy.sourceValue(source.value),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}
