// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/compare_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The two metric pills and the word between them; a tap opens the picker.
class ComparePickers extends StatelessWidget {
  const ComparePickers({
    super.key,
    required this.first,
    required this.second,
    required this.onTap,
  });

  /// The metric the page compares from, which the route sets.
  final String first;

  /// The metric it compares with.
  final String second;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _PickerPill(name: first, swatch: td.ink, onTap: onTap),
        ),
        Text(
          CompareCopy.versus,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
        Expanded(
          child: _PickerPill(name: second, swatch: td.acx, onTap: onTap),
        ),
      ],
    );
  }
}

/// One 34 px picker pill: its line's colour, the metric's name and a chevron.
class _PickerPill extends StatelessWidget {
  const _PickerPill({
    required this.name,
    required this.swatch,
    required this.onTap,
  });

  final String name;
  final Color swatch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            Container(
              width: 14,
              height: 4,
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwMedium,
                  color: td.ink,
                ),
              ),
            ),
            Icon(TdIcons.chevronDown, size: 14, color: td.mut),
          ],
        ),
      ),
    );
  }
}

/// The two overlaid lines over their normal band, with the period's axis.
class CompareChartCard extends StatelessWidget {
  const CompareChartCard({
    super.key,
    required this.days,
    required this.axis,
    required this.firstLegend,
    required this.secondLegend,
  });

  /// The served days, oldest first.
  final List<CompareDay> days;

  /// The period's day keys, oldest first.
  final List<String> axis;

  final String firstLegend;
  final String secondLegend;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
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
          Row(
            children: [
              Text(
                CompareCopy.chartCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: 1,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              _LegendKey(color: td.ink, label: firstLegend),
              const SizedBox(width: TdSize.sp10),
              _LegendKey(color: td.acx, label: secondLegend),
            ],
          ),
          SizedBox(
            height: 110,
            child: CustomPaint(
              painter: _CompareChartPainter(
                days: days,
                axis: axis,
                ink: td.ink,
                accent: td.acx,
                band: td.well,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (_, day) in _axisLabels().indexed)
                Text(
                  CompareCopy.axisDay(day),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    letterSpacing: 1,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// OpenPencil's three labels: the first day, the fifteenth and the last.
  List<String> _axisLabels() {
    if (axis.length < 3) return axis;
    return [axis.first, axis[axis.length ~/ 2 - 1], axis.last];
  }
}

/// One 10 px key and its word under the card head.
class _LegendKey extends StatelessWidget {
  const _LegendKey({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp5,
      children: [
        Container(
          width: TdSize.sp10,
          height: TdSize.sp10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}

/// The two lines and the band the metrics sit in.
class _CompareChartPainter extends CustomPainter {
  _CompareChartPainter({
    required this.days,
    required this.axis,
    required this.ink,
    required this.accent,
    required this.band,
  });

  final List<CompareDay> days;

  /// The period's day keys, oldest first.
  final List<String> axis;

  final Color ink;
  final Color accent;
  final Color band;

  /// The band OpenPencil draws behind the lines: the middle of the chart, in well.
  static const double _bandTop = 30;
  static const double _bandHeight = 46;

  /// The gap a line keeps from the chart's top and bottom edges.
  static const double _lineGap = 10;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, _bandTop, size.width, _bandHeight),
        const Radius.circular(TdSize.rMd),
      ),
      Paint()..color = band,
    );
    _line(canvas, size, (day) => day.a, ink);
    _line(canvas, size, (day) => day.b, accent);
  }

  void _line(
    Canvas canvas,
    Size size,
    double? Function(CompareDay) value,
    Color color,
  ) {
    final byDay = {for (final day in days) day.dayKey: day};
    final points = <Offset>[];
    final values = <double>[];
    for (var index = 0; index < axis.length; index++) {
      final day = byDay[axis[index]];
      final reading = day == null ? null : value(day);
      if (reading == null) continue;
      values.add(reading);
      points.add(Offset(_x(size, index), reading));
    }
    if (values.length < 2) return;

    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high == low) {
      low -= 1;
      high += 1;
    }
    final span = size.height - _lineGap * 2;
    final path = Path();
    for (final (index, point) in points.indexed) {
      final y = size.height - _lineGap - (point.dy - low) / (high - low) * span;
      if (index == 0) {
        path.moveTo(point.dx, y);
      } else {
        path.lineTo(point.dx, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  double _x(Size size, int index) =>
      axis.length < 2 ? 0 : size.width * index / (axis.length - 1);

  @override
  bool shouldRepaint(_CompareChartPainter old) =>
      old.days != days || old.axis != axis || old.ink != ink;
}

/// The sheet over the scrim: the metric search, the rows and the apply.
///
/// The search filters the sheet's own rows; picking a row reads the pair
/// again and closes the sheet.
class ComparePickerSheet extends StatefulWidget {
  const ComparePickerSheet({super.key, required this.controller});

  final CompareController controller;

  @override
  State<ComparePickerSheet> createState() => _ComparePickerSheetState();
}

class _ComparePickerSheetState extends State<ComparePickerSheet> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final controller = widget.controller;
    final query = _query.text.trim().toLowerCase();
    final rows = [
      for (final id in controller.pickerRows)
        if (query.isEmpty ||
            CompareCopy.metricName(id).toLowerCase().contains(query))
          id,
    ];
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closePicker,
            child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
          ),
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: 0.79,
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  TdSize.sp20,
                  TdSize.sp12,
                  TdSize.sp20,
                  TdSize.sp20,
                ),
                decoration: BoxDecoration(
                  color: td.card,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(TdSize.rCard),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp10,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: td.line,
                          borderRadius: BorderRadius.circular(TdSize.rBar),
                        ),
                      ),
                    ),
                    Text(
                      CompareCopy.pickerCaption(
                        CompareCopy.metricName(controller.metricA.value),
                      ),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwMedium,
                        color: td.mut,
                        letterSpacing: 1,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                    SizedBox(
                      height: 38,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              CompareCopy.pickHeading,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsNum30,
                                fontWeight: TdWeight.fwBold,
                                color: td.ink,
                              ),
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: controller.closePicker,
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: td.well,
                                borderRadius: BorderRadius.circular(TdSize.rXl),
                              ),
                              child: Icon(TdIcons.x, size: 16, color: td.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _SearchField(
                      controller: _query,
                      onChanged: (_) => setState(() {}),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: TdSize.sp10,
                      children: [
                        for (final id in rows)
                          _PickerRow(
                            id: id,
                            controller: controller,
                            onTap: () => controller.pickSecond(id),
                          ),
                      ],
                    ),
                    _CompareButton(
                      onTap: () =>
                          controller.pickSecond(controller.metricB.value),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The 38 px well field OpenPencil draws over the rows.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.search, size: 16, color: td.mut),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwRegular,
                color: td.ink,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: CompareCopy.searchHint,
                hintStyle: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One 44 px metric row: its icon, its name and its reading or the check that
/// marks the pair's current second metric.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.id,
    required this.controller,
    required this.onTap,
  });

  final String id;
  final CompareController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final picked = controller.metricB.value == id;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: td.line)),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(CompareCopy.metricIcon(id), size: 20, color: td.acx),
            Expanded(
              child: Text(
                CompareCopy.metricName(id),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwMedium,
                  color: td.ink,
                ),
              ),
            ),
            if (picked)
              Icon(TdIcons.check, size: 18, color: td.acx)
            else
              Obx(() {
                final value = controller.pickerValue(id);
                return Text(
                  value == null
                      ? HealthMetricsCopy.dash
                      : CompareCopy.pickerValue(id, value),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

/// The sheet's 48 px accent button.
class _CompareButton extends StatelessWidget {
  const _CompareButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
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
            Icon(TdIcons.arrowLeftRight, size: 18, color: td.onac),
            Text(
              CompareCopy.compareButton,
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
    );
  }
}
