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

  const HrZoneBreakdown({required this.zones, required this.totalSeconds});

  bool get hasData => totalSeconds > 0;
}

const int _maxGapSeconds = 120; // cap dwell per sample so gaps don't inflate
const int _tailSeconds = 60; // nominal dwell for the final sample

/// Compute time-in-zone from HR samples. Zones are fractions of [maxHr]
/// (defaults to a fixed reference so an easy session reads as low-zone,
/// matching how wearables bucket effort against true max HR).
HrZoneBreakdown computeHrZones(List<HeartRateSample> samples, {int? maxHr}) {
  final ref = (maxHr == null || maxHr <= 0) ? defaultMaxHrFallback : maxHr;

  final bounds = <int>[for (final f in hrZoneLowerFractions) (ref * f).round()];
  final acc = List<int>.filled(hrZoneLowerFractions.length, 0);

  final sorted = [...samples]
    ..sort((a, b) => a.sampledAt.compareTo(b.sampledAt));
  for (var i = 0; i < sorted.length; i++) {
    final dwell = i < sorted.length - 1
        ? sorted[i + 1].sampledAt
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

/// The five zone start percentages every profile begins with.
const List<double> defaultZoneStartsPct = [50, 60, 70, 80, 90];

/// True when [starts] are the five usual 50 to 90 zones, which the server
/// stores as no custom value.
bool isDefaultZoneStarts(List<double> starts) {
  if (starts.length != defaultZoneStartsPct.length) return false;
  for (var i = 0; i < starts.length; i++) {
    if (starts[i] != defaultZoneStartsPct[i]) return false;
  }
  return true;
}

/// A heart rate outside this range is not a reading (30 to 230 bpm).
const int minValidBpm = 30;
const int maxValidBpm = 230;

/// A manually tested maximum is only taken from 120 through 230 bpm.
const int minManualMaxHr = 120;
const int maxManualMaxHr = 230;

/// A strap PAI profile maximum is only taken from 140 through 225 bpm.
const int minStrapMaxHr = 140;
const int maxStrapMaxHr = 225;

/// True when [bpm] is a heart rate the app accepts as a reading.
bool isValidBpm(int bpm) => bpm >= minValidBpm && bpm <= maxValidBpm;

/// True when [starts] are five finite, strictly rising percentages, the first
/// at least 30 and the last below 100.
bool validZoneStarts(List<double> starts) {
  if (starts.length != 5) return false;
  for (var i = 0; i < starts.length; i++) {
    if (!starts[i].isFinite) return false;
    if (i > 0 && starts[i] <= starts[i - 1]) return false;
  }
  return starts.first >= 30 && starts.last < 100;
}

/// The age in whole years on [today] for [birthDate].
int ageOn(DateTime birthDate, {required DateTime today}) {
  var age = today.year - birthDate.year;
  if (today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day)) {
    age -= 1;
  }
  return age;
}

/// Where a personal maximum heart rate came from.
enum MaxHrSource { manual, learned, age, strap, fallback }

/// A maximum heart rate with its source.
class MaxHr {
  const MaxHr(this.bpm, this.source);

  final int bpm;
  final MaxHrSource source;
}

/// The maximum heart rate the phone works out alone, in priority order: a
/// manual value from 120 to 230, the Tanaka estimate `208 - 0.7 x age` for an
/// age of 10 to 100, a strap PAI profile maximum from 140 to 225, else 190.
MaxHr resolveLocalMaxHr({int? manual, int? age, int? strapMax}) {
  if (manual != null && manual >= minManualMaxHr && manual <= maxManualMaxHr) {
    return MaxHr(manual, MaxHrSource.manual);
  }
  if (age != null && age >= 10 && age <= 100) {
    return MaxHr((208 - 0.7 * age).round(), MaxHrSource.age);
  }
  if (strapMax != null &&
      strapMax >= minStrapMaxHr &&
      strapMax <= maxStrapMaxHr) {
    return MaxHr(strapMax, MaxHrSource.strap);
  }
  return const MaxHr(defaultMaxHrFallback, MaxHrSource.fallback);
}

/// The five heart-rate zones for one [maxHr] and its zone [startsPct].
///
/// Zones are numbered 1 to 5. Zone `i` starts at `ceil(start x max / 100 -
/// 0.001)` bpm and ends one bpm before the next start; the fifth is open.
class HrZoneModel {
  const HrZoneModel({
    required this.maxHr,
    this.startsPct = defaultZoneStartsPct,
  });

  final int maxHr;
  final List<double> startsPct;

  /// The first bpm of [zone], 1 to 5.
  int startBpm(int zone) => zoneStartBpmForPct(startsPct[zone - 1], maxHr);

  /// The last bpm of [zone], or null for the open fifth zone.
  int? endBpm(int zone) => zone >= 5 ? null : startBpm(zone + 1) - 1;

  /// The zone of [bpm], 1 to 5, or null below the first zone's start.
  int? zoneOf(int bpm) {
    final pct = bpm * 100 / maxHr;
    int? zone;
    for (var i = 0; i < startsPct.length; i++) {
      if (pct >= startsPct[i] - 0.001) zone = i + 1;
    }
    return zone;
  }

  /// The zone a live reading shows: a valid reading below the first zone
  /// reads as zone 1, and a missing or invalid reading has none.
  int? liveZoneOf(int? bpm) {
    if (bpm == null || !isValidBpm(bpm)) return null;
    return zoneOf(bpm) ?? 1;
  }
}

/// The bpm that starts a zone at [pct] percent of [maxHr].
int zoneStartBpmForPct(double pct, int maxHr) =>
    (pct * maxHr / 100 - 0.001).ceil();

/// True when [startsPct] are five whole percentages that are valid for
/// [maxHr]: the shared percentage rules, adjacent zone starts at least 2 bpm
/// apart, and the last start below [maxHr].
bool validZoneStartsForMax(List<double> startsPct, int maxHr) {
  if (!validZoneStarts(startsPct)) return false;
  for (final pct in startsPct) {
    if ((pct - pct.roundToDouble()).abs() > 1e-9) return false;
  }
  final starts = [
    for (final pct in startsPct) zoneStartBpmForPct(pct, maxHr),
  ];
  for (var i = 1; i < starts.length; i++) {
    if (starts[i] - starts[i - 1] < 2) return false;
  }
  return starts.last < maxHr;
}

/// The whole percentage from 30 to 99 whose zone starts at [startBpm] for
/// [maxHr].
///
/// The percentages around the exact ratio are tried and the lowest one whose
/// zone start equals [startBpm] wins. When no whole percentage lands on it
/// (possible at a high maximum), the nearest zone start wins, ties to the
/// lower percentage.
int zoneStartPctForBpm({required int startBpm, required int maxHr}) {
  final exact = startBpm * 100 / maxHr;
  final candidates = <int>{
    for (var pct = exact.floor() - 2; pct <= exact.ceil() + 2; pct++) pct,
  }.where((pct) => pct >= 30 && pct < 100).toList()
    ..sort();
  if (candidates.isEmpty) return exact.clamp(30, 99).round();
  for (final pct in candidates) {
    if (zoneStartBpmForPct(pct.toDouble(), maxHr) == startBpm) return pct;
  }
  var best = candidates.first;
  for (final pct in candidates.skip(1)) {
    final gap = (zoneStartBpmForPct(pct.toDouble(), maxHr) - startBpm).abs();
    final bestGap =
        (zoneStartBpmForPct(best.toDouble(), maxHr) - startBpm).abs();
    if (gap < bestGap || (gap == bestGap && pct < best)) best = pct;
  }
  return best;
}

/// The whole percentage that starts the zone after an upper edge of
/// [edgeBpm]: the next zone starts one bpm above the edge (135 stores the
/// start 136).
int zoneStartPctForUpperEdge({required int edgeBpm, required int maxHr}) =>
    zoneStartPctForBpm(startBpm: edgeBpm + 1, maxHr: maxHr);

/// Converts five draft zone start bpms to whole percentages for [maxHr],
/// keeping them strictly rising.
List<int> zoneStartsPctForStartsBpm({
  required List<int> startsBpm,
  required int maxHr,
}) {
  final pcts = [
    for (final bpm in startsBpm)
      zoneStartPctForBpm(startBpm: bpm, maxHr: maxHr),
  ];
  for (var i = 1; i < pcts.length; i++) {
    if (pcts[i] <= pcts[i - 1]) pcts[i] = pcts[i - 1] + 1;
  }
  if (pcts.isNotEmpty && pcts.last >= 100) pcts[pcts.length - 1] = 99;
  for (var i = pcts.length - 2; i >= 0; i--) {
    if (pcts[i] >= pcts[i + 1]) pcts[i] = pcts[i + 1] - 1;
  }
  return pcts;
}
