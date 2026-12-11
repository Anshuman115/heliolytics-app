// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_copy.dart';

/// The hourly card: the route hour on top, the split bars, the axis and the
/// figures or the rows the state adds under it.
class DistanceChartCard extends StatelessWidget {
  const DistanceChartCard({
    super.key,
    required this.controller,
    required this.state,
    this.onActivity,
  });

  final DistanceController controller;
  final DistancePageState state;

  /// Opens the workout behind the route hour; null while it is unknown.
  final VoidCallback? onActivity;

  static const double _dayTotalBars = 86;
  static const double _splitBars = 70;

  bool get _fromRoute => state == DistancePageState.fromRoute;

  bool get _estimated => state == DistancePageState.estimated;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final activity = controller.routeActivity;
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
          if (_fromRoute && activity != null)
            _PickedHour(
              time: DistanceCopy.pickedTime(
                controller.routeStartClock ?? '',
                controller.routeEndClock ?? '',
              ),
              value: DistanceCopy.routeLine(controller.routeKm),
            ),
          Row(
            children: [
              Text(
                DistanceCopy.chartCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: TdSize.lsCaps,
                ),
              ),
              const Spacer(),
              if (!_estimated) ...[
                _LegendKey(color: td.dg, label: DistanceCopy.legendRoute),
                const SizedBox(width: TdSize.sp10),
              ],
              _LegendKey(color: td.df, label: DistanceCopy.legendSteps),
            ],
          ),
          SizedBox(
            height: state == DistancePageState.dayTotal
                ? _dayTotalBars
                : _splitBars,
            width: double.infinity,
            child: CustomPaint(
              painter: DistanceBarsPainter(
                hourly: controller.hourly,
                routeColor: _fromRoute ? td.ac : td.dg,
                stepColor: _fromRoute ? td.dl : td.df,
                emptyColor: td.line,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final hour in DistanceCopy.axisHours)
                Text(
                  hour,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwSemibold,
                    color: td.mut,
                  ),
                ),
            ],
          ),
          if (state == DistancePageState.dayTotal) ...[
            Row(
              spacing: TdSize.sp8,
              children: [
                _Figure(
                  label: DistanceCopy.figureRoute,
                  value: DistanceCopy.km(controller.routeKm),
                ),
                _Figure(
                  label: DistanceCopy.figureSteps,
                  value: DistanceCopy.km(controller.stepKm),
                ),
                _Figure(
                  label: DistanceCopy.figureTotal,
                  value: DistanceCopy.count(controller.stepsTotal),
                ),
              ],
            ),
          ],
          if (_fromRoute && activity != null) _activityRow(context, activity),
          if (_estimated) _estimateRows(context),
        ],
      ),
    );
  }

  Widget _activityRow(BuildContext context, ActivityMetric activity) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onActivity,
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
              activity.title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: td.ink,
              ),
            ),
            const Spacer(),
            Text(
              DistanceCopy.phoneGps,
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
    );
  }

  Widget _estimateRows(BuildContext context) {
    final height = controller.heightCm;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          _EstimateLabel(
            icon: TdIcons.footprints,
            text: DistanceCopy.fromSteps(controller.stepsTotal),
          ),
          if (height != null)
            _EstimateLabel(
              icon: TdIcons.ruler,
              text: DistanceCopy.strideFrom(height),
            ),
          const _EstimateLabel(
            icon: TdIcons.smartphone,
            text: DistanceCopy.carryPhone,
          ),
        ],
      ),
    );
  }
}

/// One key in the card's head: a 10 px dot and its word.
class _LegendKey extends StatelessWidget {
  const _LegendKey({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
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
            color: context.td.mut,
          ),
        ),
      ],
    );
  }
}

/// The route hour above the chart: when it ran and how far it went.
class _PickedHour extends StatelessWidget {
  const _PickedHour({required this.time, required this.value});

  final String time;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.mapPin, size: TdSize.sp16, color: td.acx),
          Text(
            time,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the three figures under the hours.
class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 1,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line under the estimated chart: what the estimate read and what it
/// needs.
class _EstimateLabel extends StatelessWidget {
  const _EstimateLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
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

/// The 24 stacked bars: route above steps, a 3 px stub for an hour that
/// recorded nothing, and a full bar on the tallest hour.
class DistanceBarsPainter extends CustomPainter {
  const DistanceBarsPainter({
    required this.hourly,
    required this.routeColor,
    required this.stepColor,
    required this.emptyColor,
  });

  final List<DistanceHour> hourly;
  final Color routeColor;
  final Color stepColor;
  final Color emptyColor;

  static const double _gap = 3;
  static const double _stub = 3;
  static const double _segmentGap = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final byHour = <int, DistanceHour>{
      for (final hour in hourly)
        if (hour.hour >= 0 && hour.hour < 24) hour.hour: hour,
    };
    var maxTotal = 0.0;
    for (final hour in byHour.values) {
      final total = hour.routeM + hour.stepM;
      if (total > maxTotal) maxTotal = total;
    }
    final columnWidth = (size.width - _gap * 23) / 24;
    final full = size.height - _stub;
    for (var hour = 0; hour < 24; hour++) {
      final data = byHour[hour];
      final total = data == null ? 0.0 : data.routeM + data.stepM;
      final left = hour * (columnWidth + _gap);
      if (total <= 0 || maxTotal <= 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height - _stub, columnWidth, _stub),
            const Radius.circular(TdSize.rBar),
          ),
          Paint()..color = emptyColor,
        );
        continue;
      }
      final height = (total / maxTotal * full).clamp(_stub, full).toDouble();
      final routeM = data!.routeM;
      final stepM = data.stepM;
      if (routeM > 0 && stepM > 0) {
        final inner = height - _segmentGap;
        final stepHeight = (stepM / total * inner)
            .clamp(_stub, inner)
            .toDouble();
        final routeHeight = inner - stepHeight;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              left,
              size.height - stepHeight,
              columnWidth,
              stepHeight,
            ),
            const Radius.circular(TdSize.rBar),
          ),
          Paint()..color = stepColor,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height - height, columnWidth, routeHeight),
            const Radius.circular(TdSize.rBar),
          ),
          Paint()..color = routeColor,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height - height, columnWidth, height),
            const Radius.circular(TdSize.rBar),
          ),
          Paint()..color = routeM > 0 ? routeColor : stepColor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(DistanceBarsPainter old) =>
      old.hourly != hourly ||
      old.routeColor != routeColor ||
      old.stepColor != stepColor;
}
