// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/td_tabular_figures.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// A day's skin temperature with one reading written out: the latest until a
/// touch on the line picks another. The arrows step by one reading, because a
/// finger covers several minutes.
class TempMinutes extends StatefulWidget {
  const TempMinutes({super.key, required this.points, required this.count});

  /// Every reading in time order, each with a value.
  final List<TrendChartPoint> points;
  final String count;

  @override
  State<TempMinutes> createState() => _TempMinutesState();
}

class _TempMinutesState extends State<TempMinutes> {
  /// The time picked, kept when a sync brings more readings.
  double? _minute;

  void _pick(double minute) =>
      setState(() => _minute = widget.points[_nearest(minute)].x);

  int _nearest(double minute) {
    final points = widget.points;
    var best = 0;
    for (var index = 1; index < points.length; index++) {
      if ((points[index].x - minute).abs() < (points[best].x - minute).abs()) {
        best = index;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const SizedBox.shrink();
    final minute = _minute;
    final at = minute == null ? points.length - 1 : _nearest(minute);
    final reading = points[at];
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            TrendArrow(
              icon: TdIcons.chevronLeft,
              label: TrendsCopy.readingBefore,
              onTap: at == 0 ? null : () => _pick(points[at - 1].x),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text.rich(
                  TextSpan(
                    text: TrendsCopy.clockAt(reading.x),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      color: colors.mut,
                      fontFeatures: tdTabularFigures,
                    ),
                    children: [
                      const TextSpan(text: '  '),
                      TextSpan(
                        text: ChartCopy.withUnit(
                          reading.value!.toStringAsFixed(2),
                          TrendsCopy.degrees,
                        ),
                        style: TextStyle(
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            TrendArrow(
              icon: TdIcons.chevronRight,
              label: TrendsCopy.readingAfter,
              onTap: at == points.length - 1
                  ? null
                  : () => _pick(points[at + 1].x),
            ),
          ],
        ),
        TrendDayLine(
          metric: TrendsCopy.metricLabel(TrendsMetric.temp),
          unit: TrendsCopy.degrees,
          points: points,
          height: 112,
          format: (value) => value.toStringAsFixed(2),
          count: widget.count,
          picked: minute == null ? null : reading,
          onPick: _pick,
        ),
      ],
    );
  }
}
