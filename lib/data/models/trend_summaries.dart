import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/data/models/verdict.dart';

/// Periods the Trends screen can show.
///
/// [year] is only offered by the Recovery row: it draws 52 weekly averages
/// from the year trend route, not a daily series. The other rows keep their
/// four periods and draw the Y tile as a locked range.
enum TrendPeriod {
  day(1),
  week(7),
  month(30),
  sixMonths(180),
  year(365);

  const TrendPeriod(this.days);

  /// Days covered by the period, today included.
  final int days;

  /// First day of the period ending on [toDayKey].
  String fromDayKey(String toDayKey) => shiftDayKey(toDayKey, 1 - days);
}

/// One bar of a Trends chart. Daily periods repeat the day key; the six-month
/// chart folds days into buckets.
class TrendPoint {
  const TrendPoint({
    required this.fromDayKey,
    required this.toDayKey,
    this.value,
  });

  final String fromDayKey;
  final String toDayKey;

  /// Null means the bucket had no reading. Never zero-filled.
  final double? value;
}

/// One recovery contributor: today's reading and the move the server reports
/// against its 30-day baseline.
class RecoveryContributor {
  const RecoveryContributor({this.value, this.delta});

  final double? value;
  final double? delta;
}

/// The Trends Recovery day frame.
class RecoveryDaySummary {
  const RecoveryDaySummary({
    required this.dayKey,
    this.readiness,
    this.verdict,
    this.status,
    this.baselineNights = 0,
    this.flags = const [],
    this.baselineAverage,
    this.nightsScored,
    this.contributors = const {},
    this.strapReadiness,
  });

  final String dayKey;
  final int? readiness;
  final Verdict? verdict;
  final ReadinessStatus? status;

  /// Nights the server counted for calibration, from readiness components.
  final int baselineNights;
  final List<String> flags;

  /// The served 30-day readiness baseline. Null when the server has none.
  final double? baselineAverage;

  /// Nights the served baseline was scored over. Null when there is none.
  final int? nightsScored;

  /// Served contributors by wire name. Missing names stay absent, so their
  /// getters return null values.
  final Map<String, RecoveryContributor> contributors;

  final StrapReadiness? strapReadiness;

  RecoveryContributor get hrv => _contributor('hrv');

  RecoveryContributor get restingHr => _contributor('sleeping_hr');

  RecoveryContributor get breath => _contributor('resp_rate');

  RecoveryContributor get sleep => _contributor('sleep');

  RecoveryContributor _contributor(String name) =>
      contributors[name] ?? const RecoveryContributor();
}

/// One sleep night, combining daily metrics with the staged session.
class SleepDaySummary {
  const SleepDaySummary({
    required this.dayKey,
    this.score,
    this.totalMins,
    this.efficiencyPct,
    this.inBedMins,
    this.awakeMins,
    this.wakeEvents,
    this.naps = 0,
    this.napSessions = const [],
    this.mainSession,
    this.deepMins,
    this.remMins,
    this.lightMins,
    this.startedAt,
    this.endedAt,
    this.stagesTruncated = false,
    this.stages = const [],
    this.sleepStress = const StressZoneBreakdown.empty(),
    this.vsPrior30AsleepMins,
    this.vsPrior30Score,
  });

  final String dayKey;

  /// The night's own session, as the sleep routes name it.
  final SleepSession? mainSession;

  final int? score;
  final int? totalMins;
  final int? efficiencyPct;
  final int? inBedMins;

  /// Null when the stage timeline was cut short, so the total is unknown.
  final int? awakeMins;

  /// Number of times the night woke. The strap's counted wakes when the
  /// server sends them, otherwise the awake stages; null without either.
  final int? wakeEvents;
  final int naps;

  /// The night's naps, oldest first, so their times and lengths can be
  /// listed under the night.
  final List<SleepSession> napSessions;
  final int? deepMins;
  final int? remMins;
  final int? lightMins;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final bool stagesTruncated;

  /// Staged intervals for the night strip, oldest first.
  final List<SleepStagePoint> stages;
  final StressZoneBreakdown sleepStress;

  /// Today's asleep minutes minus the mean of the prior 30 days.
  final int? vsPrior30AsleepMins;

  /// Today's sleep score minus the mean of the prior 30 days.
  final int? vsPrior30Score;
}

/// One stress bar: the mean stress reading in that local hour.
class StressHourPoint {
  const StressHourPoint({required this.hour, this.value});

  /// Asia/Kolkata wall-clock hour, 0 to 23. In [StressDaySummary.halfHours]
  /// the same field carries the half-hour index, 0 to 47.
  final int hour;
  final double? value;
}

/// Minutes and share per stress zone for a set of readings.
class StressZoneBreakdown {
  const StressZoneBreakdown({
    required this.minutes,
    required this.percent,
    this.average,
  });

  const StressZoneBreakdown.empty()
    : minutes = const {},
      percent = const {},
      average = null;

  /// One minute per reading, as the strap emits stress about once a minute.
  final Map<StressZone, int> minutes;

  /// Rounded share of the total, per zone.
  final Map<StressZone, int> percent;

  /// Mean reading, or null with no readings.
  final double? average;

  int get total => minutes.values.fold(0, (sum, value) => sum + value);

  bool get hasData => total > 0;

  int minutesIn(StressZone zone) => minutes[zone] ?? 0;

  int percentIn(StressZone zone) => percent[zone] ?? 0;

  /// Zone of the mean reading.
  StressZone? get zone => average == null ? null : stressZoneOf(average!);

  /// Share of readings in the high zone, as on the Sleep day frame.
  int get highPercent => percentIn(StressZone.high);

  factory StressZoneBreakdown.fromSamples(List<HealthSample> samples) {
    final split = splitStressByZone(samples);
    final total = split.total;
    return StressZoneBreakdown(
      minutes: split.minutes,
      percent: {
        for (final zone in StressZone.values)
          zone: total == 0 ? 0 : (split.minutesIn(zone) * 100 / total).round(),
      },
      average: samples.isEmpty
          ? null
          : samples.fold<double>(0, (sum, sample) => sum + sample.value) /
                samples.length,
    );
  }
}

/// The Trends Stress day frame.
class StressDaySummary {
  const StressDaySummary({
    required this.dayKey,
    this.average,
    this.latestAt,
    this.latestValue,
    this.hours = const [],
    this.halfHours = const [],
    this.wholeDay = const StressZoneBreakdown.empty(),
    this.duringSleep = const StressZoneBreakdown.empty(),
    this.sleep,
  });

  final String dayKey;

  /// The day's own average from daily metrics.
  final double? average;

  /// Latest stress reading on the day.
  final DateTime? latestAt;
  final double? latestValue;

  /// 24 bars, local hours with no reading left null.
  final List<StressHourPoint> hours;

  /// 48 bars of the local day, index 0 to 47 where 0 is 00:00 and 47 is
  /// 23:30. Each point's [StressHourPoint.hour] is the half-hour index, and
  /// a half hour with no reading is null.
  final List<StressHourPoint> halfHours;
  final StressZoneBreakdown wholeDay;
  final StressZoneBreakdown duringSleep;

  /// The night that ended on this day, for the shaded chart span.
  final SleepSession? sleep;
}

/// The Trends Recovery range frame (W, M and 6M).
class RecoveryTrendSummary {
  const RecoveryTrendSummary({
    required this.fromDayKey,
    required this.toDayKey,
    this.today,
    this.average,
    this.goodDays = 0,
    this.fairDays = 0,
    this.lowDays = 0,
    this.bands = const [],
    this.points = const [],
  });

  final String fromDayKey;
  final String toDayKey;
  final int? today;
  final double? average;
  final int goodDays;
  final int fairDays;
  final int lowDays;

  /// Served band per daily point, aligned with [points]. Empty for the
  /// six-month buckets, which have no single band.
  final List<ReadinessBand?> bands;
  final List<TrendPoint> points;
}

/// The Trends Sleep range frame (W, M and 6M).
class SleepTrendSummary {
  const SleepTrendSummary({
    required this.fromDayKey,
    required this.toDayKey,
    this.today,
    this.averageScore,
    this.averageAsleepMins,
    this.averageEfficiencyPct,
    this.shortNights = 0,
    this.points = const [],
  });

  final String fromDayKey;
  final String toDayKey;
  final int? today;
  final double? averageScore;
  final int? averageAsleepMins;
  final int? averageEfficiencyPct;

  /// Nights under the app's short-sleep threshold.
  final int shortNights;
  final List<TrendPoint> points;
}

/// The Trends Stress range frame (W, M and 6M).
class StressTrendSummary {
  const StressTrendSummary({
    required this.fromDayKey,
    required this.toDayKey,
    this.today,
    this.average,
    this.lowDays = 0,
    this.mediumDays = 0,
    this.highDays = 0,
    this.points = const [],
  });

  final String fromDayKey;
  final String toDayKey;
  final double? today;
  final double? average;
  final int lowDays;
  final int mediumDays;
  final int highDays;
  final List<TrendPoint> points;
}
