// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/vo2_max_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The age scale: the five bands for the user's group, the band the estimate
/// falls in, and where the number sits against them.
class Vo2MaxScaleCard extends StatelessWidget {
  const Vo2MaxScaleCard({super.key, required this.controller});

  final Vo2MaxController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final bands = controller.bands;
    if (bands.isEmpty) return const SizedBox.shrink();
    final selected = controller.bandIndex;
    final value = controller.value;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                controller.scaleCaption ?? '',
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
                  child: Center(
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

/// One point of the estimate line: its day, its value and whether it is the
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

/// The estimate card: the good band behind the line, the run estimates along
/// it, the axis and the way into the sources sheet.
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
    final band = controller.band;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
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
          if (controller.sources.isNotEmpty)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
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
                    Text(
                      Vo2MaxCopy.chartCaption,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwMedium,
                        color: td.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      Vo2MaxCopy.runsCount(controller.runsCount),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                    Icon(TdIcons.chevronRight, size: TdSize.sp16, color: td.mut),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<String> _axisLabels(List<Vo2MaxDayTotal> totals) {
    if (totals.isEmpty) return const [];
    final middle = totals[totals.length >= 15 ? 14 : totals.length ~/ 2];
    return [
      for (final day in [totals.first, middle, totals.last])
        Vo2MaxCopy.axisLabel(_date(day.dayKey)),
    ];
  }

  DateTime _date(String dayKey) {
    try {
      return dayKeyToDate(dayKey);
    } on FormatException {
      return DateTime.utc(2026);
    }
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

/// The needs-profile row: the field to add, what it unlocks, and the way to
/// the profile.
class Vo2MaxProfileBanner extends StatelessWidget {
  const Vo2MaxProfileBanner({super.key, required this.field});

  final Vo2ProfileField field;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (title, subtitle) = switch (field) {
      Vo2ProfileField.birthDate => (
        Vo2MaxCopy.addBirthDate,
        Vo2MaxCopy.addBirthDateSub,
      ),
      Vo2ProfileField.sex => (Vo2MaxCopy.addSex, Vo2MaxCopy.addSexSub),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.userRound, size: 22, color: td.onac),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
          TdPill(
            label: Vo2MaxCopy.profile,
            tone: PillTone.ink,
            size: PillSize.regular,
            onTap: () => Get.toNamed<void>(Routes.profileEdit),
          ),
        ],
      ),
    );
  }
}

/// The sources sheet over the value: every run behind the estimate, newest
/// first, and what the estimate needs.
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
    final value = controller.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp12,
        TdSize.sp20,
        TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
          Text(
            Vo2MaxCopy.sheetCaption(value?.round() ?? 0),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                Vo2MaxCopy.sourcesTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum30,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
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
          _label(context, TdIcons.heartPulse, Vo2MaxCopy.heartRateAgainstPace),
          _label(context, TdIcons.smartphone, Vo2MaxCopy.paceNeedsGps),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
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
    final sport = source.sportName ?? '';
    final walking = sport.toLowerCase().contains('walk');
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
          Text(
            Vo2MaxCopy.sourceRow(sport, _dayLabel(source.dayKey)),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: td.ink,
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

  String _dayLabel(String dayKey) {
    try {
      return Vo2MaxCopy.sourceDay(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  Widget _label(BuildContext context, IconData icon, String text) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(icon, size: TdSize.sp16, color: td.acx),
        Text(
          text,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }
}
