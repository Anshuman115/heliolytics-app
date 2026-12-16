import 'package:heliolytics/app/data/models/hr_sample.dart';

/// HR-zone lower bounds as a fraction of max HR (rest + standard 5-zone model).
const List<double> hrZoneLowerFractions = [0.0, 0.5, 0.6, 0.7, 0.8, 0.9];
const int defaultMaxHrFallback = 190;

class HrZone {
  final int index; // 0 (rest) .. 5 (max)
  final int lowBpm;
  final int? highBpm; // null = open-ended top zone
  final int seconds;

  const HrZone({
    required this.index,
    required this.lowBpm,
    this.highBpm,
    required this.seconds,
  });
}

class HrZoneBreakdown {
  final List<HrZone> zones; // ascending, index 0..5
  final int totalSeconds;

  const HrZoneBreakdown({
    required this.zones,
    required this.totalSeconds,
  });

  bool get hasData => totalSeconds > 0;
}

const int _maxGapSeconds = 120; // cap dwell per sample so gaps don't inflate
const int _tailSeconds = 60; // nominal dwell for the final sample

/// Compute time-in-zone from HR samples. Zones are fractions of [maxHr]
/// (defaults to a fixed reference so an easy session reads as low-zone,
/// matching how wearables bucket effort against true max HR).
HrZoneBreakdown computeHrZones(List<HeartRateSample> samples, {int? maxHr}) {
  final ref = (maxHr == null || maxHr <= 0) ? defaultMaxHrFallback : maxHr;

  final bounds = <int>[
    for (final f in hrZoneLowerFractions) (ref * f).round(),
  ];
  final acc = List<int>.filled(hrZoneLowerFractions.length, 0);

  final sorted = [...samples]..sort((a, b) => a.sampledAt.compareTo(b.sampledAt));
  for (var i = 0; i < sorted.length; i++) {
    final dwell = i < sorted.length - 1
        ? sorted[i + 1]
            .sampledAt
            .difference(sorted[i].sampledAt)
            .inSeconds
            .clamp(0, _maxGapSeconds)
        : _tailSeconds;
    acc[_zoneFor(sorted[i].bpm, bounds)] += dwell;
  }

  final total = acc.fold<int>(0, (a, b) => a + b);
  final zones = <HrZone>[
    for (var i = 0; i < bounds.length; i++)
      HrZone(
        index: i,
        lowBpm: bounds[i],
        highBpm: i < bounds.length - 1 ? bounds[i + 1] : null,
        seconds: acc[i],
      ),
  ];
  return HrZoneBreakdown(zones: zones, totalSeconds: total);
}

int _zoneFor(int bpm, List<int> bounds) {
  var z = 0;
  for (var i = 0; i < bounds.length; i++) {
    if (bpm >= bounds[i]) z = i;
  }
  return z;
}

/// The six zone lower bounds of the app's rest plus five zone model for
/// [maxHr].
///
/// The OpenPencil bands are continuous whole-bpm ranges: Z1 starts at 50 % of max
/// HR, and each later zone starts one bpm above the previous band's end.
List<int> hrZoneLowerBounds(int maxHr) {
  final ref = maxHr <= 0 ? defaultMaxHrFallback : maxHr;
  final bounds = <int>[0, (ref * hrZoneLowerFractions[1]).round()];
  for (var zone = 1; zone <= 4; zone++) {
    final end = zone == 1
        ? (ref * hrZoneLowerFractions[2]).round() - 1
        : (ref * hrZoneLowerFractions[zone + 1]).round();
    bounds.add(end + 1);
  }
  return bounds;
}

/// The zone ordinal of [bpm] among [lowerBounds], from 0 (rest) to 5.
int hrZoneFor(int bpm, List<int> lowerBounds) => _zoneFor(bpm, lowerBounds);

/// The estimated maximum heart rate from [birthDate] on [today], or null when
/// the date gives no usable age.
int? maxHrFromBirthDate(DateTime birthDate, {required DateTime today}) {
  var age = today.year - birthDate.year;
  if (today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day)) {
    age -= 1;
  }
  if (age <= 0) return null;
  return 220 - age;
}
