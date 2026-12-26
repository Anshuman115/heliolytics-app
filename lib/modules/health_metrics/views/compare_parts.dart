// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_legend.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/compare_series.dart';
import 'package:heliolytics/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';

/// The two metric pills and the word between them; a tap opens the picker for
/// the pill's side.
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

  final ValueChanged<CompareSide> onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _PickerPill(
            name: first,
            swatch: td.ink,
            onTap: () => onTap(CompareSide.first),
          ),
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
          child: _PickerPill(
            name: second,
            swatch: td.acx,
            onTap: () => onTap(CompareSide.second),
          ),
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
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34),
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  name,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: td.ink,
                  ),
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

/// The two overlaid lines, each on its own scale, with the period's axis.
class CompareChartCard extends StatelessWidget {
  const CompareChartCard({
    super.key,
    required this.days,
    required this.axis,
    required this.first,
    required this.second,
  });

  /// The served days, oldest first.
  final List<CompareDay> days;

  /// The period's day keys, oldest first.
  final List<String> axis;

  /// The two metric ids, in pill order.
  final String first;
  final String second;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final byDay = {for (final day in days) day.dayKey: day};
    final a = [for (final key in axis) byDay[key]?.a];
    final b = [for (final key in axis) byDay[key]?.b];
    final rangeA = _range(a);
    final rangeB = _range(b);
    final axisStyle = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      color: td.mut,
      letterSpacing: 1,
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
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
          if (axis.isNotEmpty)
            ChartSummary(
              label: CompareCopy.chartSummary(
                CompareCopy.axisDay(axis.first),
                CompareCopy.axisDay(axis.last),
                _summary(first, a, rangeA),
                _summary(second, b, rangeB),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: TdSize.sp10,
                    runSpacing: TdSize.sp4,
                    children: [
                      for (final (id, range, color) in [
                        (first, rangeA, td.ink),
                        (second, rangeB, td.acx),
                      ])
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: TdLegend(
                            dotColor: color,
                            label: CompareCopy.legendRange(id, range),
                            lineHeight: 15,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(
                    height: 110,
                    child: CustomPaint(
                      painter: CompareChartPainter(
                        first: a,
                        second: b,
                        ink: td.ink,
                        accent: td.acx,
                      ),
                    ),
                  ),
                  Stack(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final day in {axis.first, axis.last})
                            Text(CompareCopy.axisDay(day), style: axisStyle),
                        ],
                      ),
                      if (axis.length > 2)
                        Positioned.fill(
                          child: Align(
                            alignment: FractionalOffset(
                              middleIndex / (axis.length - 1),
                              0,
                            ),
                            child: Text(
                              CompareCopy.axisDay(axis[middleIndex]),
                              style: axisStyle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The slot the middle date names and stands under.
  int get middleIndex => (axis.length - 1) ~/ 2;

  static String _summary(
    String id,
    List<double?> values,
    (double, double)? range,
  ) => CompareCopy.lineSummary(
    id,
    range,
    missing: values.where((value) => value == null).length,
    days: values.length,
  );
}

/// The measured low and high of a line, or null when it has no reading.
(double low, double high)? _range(List<double?> values) {
  final measured = values.nonNulls;
  if (measured.isEmpty) return null;
  return (measured.reduce(math.min), measured.reduce(math.max));
}

/// The two lines, one slot per day. A day without a reading breaks its line,
/// and a reading between two such days is a dot.
class CompareChartPainter extends CustomPainter {
  const CompareChartPainter({
    required this.first,
    required this.second,
    required this.ink,
    required this.accent,
  });

  final List<double?> first;
  final List<double?> second;
  final Color ink;
  final Color accent;

  /// The gap a line keeps from the chart's top and bottom edges.
  static const double _lineGap = 10;

  static const double _stroke = 2;

  /// More than one slot is a missing day.
  static const double _maxStep = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    _line(canvas, size, first, ink);
    _line(canvas, size, second, accent);
  }

  void _line(Canvas canvas, Size size, List<double?> values, Color color) {
    final range = _range(values);
    if (range == null) return;
    final (low, high) = range;
    final span = size.height - _lineGap * 2;
    Offset at(int index) => Offset(
      values.length < 2 ? 0 : size.width * index / (values.length - 1),
      high == low
          ? size.height / 2
          : size.height - _lineGap - (values[index]! - low) / (high - low) * span,
    );
    final path = Path();
    final dot = Paint()..color = color;
    for (final (from, to) in chartRuns(
      values.length,
      x: (index) => values[index] == null ? null : index.toDouble(),
      maxStep: _maxStep,
    )) {
      if (from == to) {
        canvas.drawCircle(at(from), _stroke * 1.25, dot);
        continue;
      }
      final start = at(from);
      path.moveTo(start.dx, start.dy);
      for (var index = from + 1; index <= to; index++) {
        final point = at(index);
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(CompareChartPainter old) =>
      old.ink != ink ||
      old.accent != accent ||
      !listEquals(old.first, first) ||
      !listEquals(old.second, second);
}

/// The sheet over the scrim: the metric search, the rows and the apply.
///
/// The search filters the sheet's own rows; picking a row sets the metric on
/// [side], reads the pair again and closes the sheet. The rows scroll when the
/// screen is too short for them.
class ComparePickerSheet extends StatefulWidget {
  const ComparePickerSheet({
    super.key,
    required this.controller,
    required this.side,
  });

  final CompareController controller;

  /// The pill the sheet edits.
  final CompareSide side;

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
    final side = widget.side;
    final query = _query.text.trim().toLowerCase();
    final rows = [
      for (final id in controller.pickerRows(side))
        if (query.isEmpty ||
            CompareCopy.metricName(id).toLowerCase().contains(query))
          id,
    ];
    return Container(
      width: double.infinity,
      height: MediaQuery.sizeOf(context).height * 0.79,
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
      child: SafeArea(
        top: false,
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
                CompareCopy.metricName(controller.metricOf(side.other)),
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
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      CompareCopy.pickHeading,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum30,
                        fontWeight: TdWeight.fwBold,
                        color: td.ink,
                      ),
                    ),
                  ),
                  TdTap(
                    label: HealthMetricsCopy.close,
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
            _SearchField(controller: _query, onChanged: (_) => setState(() {})),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp10,
                  children: [
                    for (final id in rows)
                      _PickerRow(
                        id: id,
                        picked: controller.metricOf(side) == id,
                        controller: controller,
                        onTap: () => controller.pick(side, id),
                      ),
                  ],
                ),
              ),
            ),
            _CompareButton(
              onTap: () => controller.pick(side, controller.metricOf(side)),
            ),
          ],
        ),
      ),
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
      constraints: const BoxConstraints(minHeight: 38),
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
    required this.picked,
    required this.controller,
    required this.onTap,
  });

  final String id;

  /// True for the metric the edited pill holds now.
  final bool picked;
  final CompareController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      selected: picked,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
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
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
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
