import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/data/models/sleep_day.dart';

/// The outline that lifts the pale Low colour off a card; the other zones
/// carry themselves.
Color? stressZoneOutline(TdColors colors, StressZone zone) =>
    zone == StressZone.low ? colors.mut : null;

/// The key dot of one stress zone.
class StressZoneDot extends StatelessWidget {
  const StressZoneDot({super.key, required this.zone, this.size = 8});

  final StressZone zone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final outline = stressZoneOutline(colors, zone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: stressZoneColor(colors, zone.index),
        shape: BoxShape.circle,
        border: outline == null ? null : Border.all(color: outline),
      ),
    );
  }
}

/// The share of time in each zone as one bar, low to high.
class StressZoneBar extends StatelessWidget {
  const StressZoneBar({super.key, required this.weights, this.height = 8});

  /// Low, medium and high in that order. A zone at zero takes no room.
  final List<int> weights;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final radius = BorderRadius.circular(TdSize.rXs);
    return SizedBox(
      height: height,
      child: weights.every((weight) => weight <= 0)
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: radius,
              ),
              child: const SizedBox.expand(),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp2,
              children: [
                for (final zone in StressZone.values)
                  if (weights[zone.index] > 0)
                    Expanded(
                      flex: weights[zone.index],
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: stressZoneColor(colors, zone.index),
                          borderRadius: radius,
                          border: switch (stressZoneOutline(colors, zone)) {
                            null => null,
                            final outline => Border.all(color: outline),
                          },
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

/// The part of [sleep] inside the IST day [dayKey], in minutes from its
/// midnight. The hours a night spent in the day before are left out.
(double from, double to)? sleepMinutesOn(String dayKey, SleepSession? sleep) {
  if (sleep == null) return null;
  final day = dayKeyToDate(dayKey);
  final midnight = DateTime.utc(day.year, day.month, day.day);
  double minuteOf(DateTime instant) {
    final wall = istWallClock(instant);
    return DateTime.utc(
          wall.year,
          wall.month,
          wall.day,
          wall.hour,
          wall.minute,
        ).difference(midnight).inMinutes.clamp(0, Duration.minutesPerDay) *
        1.0;
  }

  final from = minuteOf(sleep.startedAt);
  final to = minuteOf(sleep.endedAt);
  return to > from ? (from, to) : null;
}
