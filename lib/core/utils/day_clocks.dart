import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';

/// The five clock times under a whole day's chart: midnight, each quarter and
/// the day's last minute.
List<DateTime> dayClocks(String dayKey) {
  final midnight = dayKeyToDate(
    dayKey,
  ).subtract(const Duration(seconds: istOffsetSec));
  return [
    for (final hour in const [0, 6, 12, 18])
      midnight.add(Duration(hours: hour)),
    midnight.add(const Duration(hours: 23, minutes: 59)),
  ];
}
