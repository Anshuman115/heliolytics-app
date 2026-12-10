import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/sample_window.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

/// Data for the Trends Recovery, Sleep and Stress rows.
///
/// Every value comes from routes the server already serves: daily metrics for
/// the day and range values, compact series for stress readings, and sleep days
/// for the stage timeline. Nothing falls back to a fixture; a failed route is
/// reported to the screen as an error.
class TrendsService {
  TrendsService({
    required DailyMetricsService dailyMetrics,
    required MetricSeriesService series,
    required SleepService sleep,
  }) : _dailyMetrics = dailyMetrics,
       _series = series,
       _sleep = sleep;

  /// Baseline and comparison window, today excluded.
  static const int priorDays = 30;

  /// Below this many baseline nights no delta is shown.
  static const int minBaselineNights = 5;

  /// Under seven hours counts as a short night on the range frame.
  static const int shortSleepMins = 420;

  /// The six-month chart folds its days into this many bars.
  static const int sixMonthBuckets = 12;

  final DailyMetricsService _dailyMetrics;
  final MetricSeriesService _series;
  final SleepService _sleep;

  /// The Recovery day frame.
  ///
  /// The 30-day baseline and the contributor deltas are computed from the
  /// served daily metrics, as the previous screen did. Ticket 023 adds
  /// `recoveryBaseline` and `contributors` to the route; when they merge this
  /// method should read them instead.
  Future<RecoveryDaySummary> recoveryDay(String dayKey) async {
    final days = await _dailyMetrics.fetchRange(
      from: shiftDayKey(dayKey, -priorDays),
      to: dayKey,
    );
    final day = _findDay(days, dayKey);
    final prior = [
      for (final item in days)
        if (item.dayKey.compareTo(dayKey) < 0) item,
    ];
    final readiness = _mean(
      prior.map((item) => item.readiness?.toDouble()).whereType<double>(),
    );
    final nightsScored = prior.where((item) => item.readiness != null).length;

    return RecoveryDaySummary(
      dayKey: dayKey,
      readiness: day?.readiness,
      verdict: day?.verdict,
      status: day?.readinessComponents?.status,
      baselineNights: day?.readinessComponents?.baselineNights ?? 0,
      flags: day?.readinessComponents?.flags ?? const [],
      baselineAverage: nightsScored >= minBaselineNights ? readiness : null,
      nightsScored: nightsScored,
      hrv: _contributor(day?.hrvRmssd, prior.map((item) => item.hrvRmssd)),
      restingHr: _contributor(
        day?.restingHr,
        prior.map((item) => item.restingHr),
      ),
      breath: _contributor(day?.respRate, prior.map((item) => item.respRate)),
      sleep: _contributor(
        day?.sleepScore?.toDouble(),
        prior.map((item) => item.sleepScore?.toDouble()),
      ),
    );
  }

  /// The Recovery W, M and 6M frames.
  ///
  /// [todayDayKey] is the day the TODAY chip shows. Leave it out when the
  /// range ends today; pass it when the chart pages back.
  Future<RecoveryTrendSummary> recoveryTrend({
    required String dayKey,
    required TrendPeriod period,
    String? todayDayKey,
  }) async {
    final from = period.fromDayKey(dayKey);
    final days = await _dailyMetrics.fetchRange(from: from, to: dayKey);
    final byKey = _byDayKey(days);
    final todayDay = await _todayDay(
      dayKey: dayKey,
      todayDayKey: todayDayKey,
      byKey: byKey,
    );

    var good = 0;
    var fair = 0;
    var low = 0;
    for (final day in days) {
      switch (day.readinessBand) {
        case ReadinessBand.good:
          good++;
        case ReadinessBand.fair:
          fair++;
        case ReadinessBand.low:
          low++;
        case null:
          break;
      }
    }

    return RecoveryTrendSummary(
      fromDayKey: from,
      toDayKey: dayKey,
      today: todayDay?.readiness,
      average: _mean(
        days.map((day) => day.readiness?.toDouble()).whereType<double>(),
      ),
      goodDays: good,
      fairDays: fair,
      lowDays: low,
      points: _points(
        from: from,
        period: period,
        byKey: byKey,
        valueOf: (day) => day?.readiness?.toDouble(),
      ),
    );
  }

  /// The Sleep W, M and 6M frames.
  ///
  /// [todayDayKey] is the day the TODAY chip shows. Leave it out when the
  /// range ends today; pass it when the chart pages back.
  Future<SleepTrendSummary> sleepTrend({
    required String dayKey,
    required TrendPeriod period,
    String? todayDayKey,
  }) async {
    final from = period.fromDayKey(dayKey);
    final days = await _dailyMetrics.fetchRange(from: from, to: dayKey);
    final byKey = _byDayKey(days);
    final todayDay = await _todayDay(
      dayKey: dayKey,
      todayDayKey: todayDayKey,
      byKey: byKey,
    );

    return SleepTrendSummary(
      fromDayKey: from,
      toDayKey: dayKey,
      today: todayDay?.sleepScore,
      averageScore: _mean(
        days.map((day) => day.sleepScore?.toDouble()).whereType<double>(),
      ),
      averageAsleepMins: _mean(
        days.map((day) => day.sleepMins?.toDouble()).whereType<double>(),
      )?.round(),
      averageEfficiencyPct: _mean(
        days
            .map((day) => day.sleepEfficiencyPct?.toDouble())
            .whereType<double>(),
      )?.round(),
      shortNights: days
          .where(
            (day) => day.sleepMins != null && day.sleepMins! < shortSleepMins,
          )
          .length,
      points: _points(
        from: from,
        period: period,
        byKey: byKey,
        valueOf: (day) => day?.sleepScore?.toDouble(),
      ),
    );
  }

  /// The Stress W, M and 6M frames.
  ///
  /// [todayDayKey] is the day the TODAY chip shows. Leave it out when the
  /// range ends today; pass it when the chart pages back.
  Future<StressTrendSummary> stressTrend({
    required String dayKey,
    required TrendPeriod period,
    String? todayDayKey,
  }) async {
    final from = period.fromDayKey(dayKey);
    final days = await _dailyMetrics.fetchRange(from: from, to: dayKey);
    final byKey = _byDayKey(days);
    final todayDay = await _todayDay(
      dayKey: dayKey,
      todayDayKey: todayDayKey,
      byKey: byKey,
    );

    var low = 0;
    var medium = 0;
    var high = 0;
    for (final day in days) {
      final value = day.stressAvg;
      if (value == null) continue;
      switch (stressZoneOf(value)) {
        case StressZone.low:
          low++;
        case StressZone.medium:
          medium++;
        case StressZone.high:
          high++;
      }
    }

    return StressTrendSummary(
      fromDayKey: from,
      toDayKey: dayKey,
      today: todayDay?.stressAvg,
      average: _mean(days.map((day) => day.stressAvg).whereType<double>()),
      lowDays: low,
      mediumDays: medium,
      highDays: high,
      points: _points(
        from: from,
        period: period,
        byKey: byKey,
        valueOf: (day) => day?.stressAvg,
      ),
    );
  }

  /// The Sleep day and Stages partial frames.
  Future<SleepDaySummary> sleepDay(String dayKey) async {
    final previousKey = shiftDayKey(dayKey, -1);
    final daysFuture = _dailyMetrics.fetchRange(
      from: shiftDayKey(dayKey, -priorDays),
      to: dayKey,
    );
    final sleepFuture = _sleep.fetchDay(dayKey);
    final previousSeriesFuture = _series.fetchSeriesForDay(previousKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);

    final days = await daysFuture;
    final sleepDay = await sleepFuture;
    final previousSamples = _stressOnly(await previousSeriesFuture);
    final samples = _stressOnly(await seriesFuture);

    final day = _findDay(days, dayKey);
    final main = sleepDay?.main;
    final sessions = <SleepSession>[if (main != null) main, ...?sleepDay?.naps];
    final stages = main?.stages ?? const <SleepStagePoint>[];
    final truncated = main?.stagesTruncated ?? false;

    final totalMins = day?.sleepMins ?? main?.totalMins;
    final priorAsleep = _mean(
      days
          .where((item) => item.dayKey.compareTo(dayKey) < 0)
          .map((item) => item.sleepMins?.toDouble())
          .whereType<double>(),
    );

    return SleepDaySummary(
      dayKey: dayKey,
      score: day?.sleepScore ?? main?.score,
      totalMins: totalMins,
      efficiencyPct: day?.sleepEfficiencyPct,
      inBedMins: day?.timeInBedMins,
      awakeMins: truncated ? null : day?.sleepWakeMins ?? main?.wakeMins,
      wakeEvents: truncated || stages.isEmpty
          ? null
          : stages.where((stage) => stage.kind == SleepStageKind.awake).length,
      naps: sleepDay?.naps.length ?? 0,
      deepMins: day?.sleepDeepMins ?? main?.deepMins,
      remMins: day?.sleepRemMins ?? main?.remMins,
      lightMins: day?.sleepLightMins ?? main?.lightMins,
      startedAt: main?.startedAt,
      endedAt: main?.endedAt,
      stagesTruncated: truncated,
      stages: stages,
      sleepStress: StressZoneBreakdown.fromSamples(
        _samplesInSessions([...previousSamples, ...samples], sessions),
      ),
      vsPrior30AsleepMins: totalMins != null && priorAsleep != null
          ? (totalMins - priorAsleep).round()
          : null,
    );
  }

  /// The Stress day frame.
  Future<StressDaySummary> stressDay(String dayKey) async {
    final previousKey = shiftDayKey(dayKey, -1);
    final dayFuture = _dailyMetrics.fetchDay(dayKey);
    final sleepFuture = _sleep.fetchDay(dayKey);
    final previousSeriesFuture = _series.fetchSeriesForDay(previousKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);

    final day = await dayFuture;
    final sleepDay = await sleepFuture;
    final previousSamples = _stressOnly(await previousSeriesFuture);
    final samples = _stressOnly(await seriesFuture);

    final main = sleepDay?.main;
    final sessions = <SleepSession>[if (main != null) main, ...?sleepDay?.naps];
    final latest = _latest(samples);

    return StressDaySummary(
      dayKey: dayKey,
      average: day?.stressAvg,
      latestAt: latest?.sampledAt,
      latestValue: latest?.value,
      hours: _hours(samples),
      wholeDay: StressZoneBreakdown.fromSamples(samples),
      duringSleep: StressZoneBreakdown.fromSamples(
        _samplesInSessions([...previousSamples, ...samples], sessions),
      ),
      sleep: main,
    );
  }

  Map<String, DayMetric> _byDayKey(List<DayMetric> days) => {
    for (final day in days) day.dayKey: day,
  };

  /// The day the TODAY chip shows. The range already has it unless the chart
  /// pages back, so only an out-of-range day costs a second request.
  Future<DayMetric?> _todayDay({
    required String dayKey,
    required String? todayDayKey,
    required Map<String, DayMetric> byKey,
  }) async {
    if (todayDayKey == null || todayDayKey == dayKey) return byKey[dayKey];
    return _dailyMetrics.fetchDay(todayDayKey);
  }

  DayMetric? _findDay(List<DayMetric> days, String dayKey) {
    for (final day in days) {
      if (day.dayKey == dayKey) return day;
    }
    return null;
  }

  List<TrendPoint> _points({
    required String from,
    required TrendPeriod period,
    required Map<String, DayMetric> byKey,
    required double? Function(DayMetric? day) valueOf,
  }) {
    if (period == TrendPeriod.sixMonths) {
      final bucketDays = period.days ~/ sixMonthBuckets;
      return [
        for (var index = 0; index < sixMonthBuckets; index++)
          _bucket(
            from: shiftDayKey(from, index * bucketDays),
            days: bucketDays,
            byKey: byKey,
            valueOf: valueOf,
          ),
      ];
    }
    return [
      for (var index = 0; index < period.days; index++)
        TrendPoint(
          fromDayKey: shiftDayKey(from, index),
          toDayKey: shiftDayKey(from, index),
          value: valueOf(byKey[shiftDayKey(from, index)]),
        ),
    ];
  }

  TrendPoint _bucket({
    required String from,
    required int days,
    required Map<String, DayMetric> byKey,
    required double? Function(DayMetric? day) valueOf,
  }) {
    var sum = 0.0;
    var count = 0;
    for (var index = 0; index < days; index++) {
      final value = valueOf(byKey[shiftDayKey(from, index)]);
      if (value == null) continue;
      sum += value;
      count++;
    }
    return TrendPoint(
      fromDayKey: from,
      toDayKey: shiftDayKey(from, days - 1),
      value: count == 0 ? null : sum / count,
    );
  }

  List<StressHourPoint> _hours(List<HealthSample> samples) {
    final buckets = <int, List<double>>{};
    for (final sample in samples) {
      final hour = istWallClock(sample.sampledAt).hour;
      (buckets[hour] ??= []).add(sample.value);
    }
    return [
      for (var hour = 0; hour < 24; hour++)
        StressHourPoint(
          hour: hour,
          value: _mean(buckets[hour] ?? const <double>[]),
        ),
    ];
  }

  List<HealthSample> _stressOnly(List<HealthSample> samples) => [
    for (final sample in samples)
      if (sample.metric == HealthSeries.stress) sample,
  ];

  List<HealthSample> _samplesInSessions(
    List<HealthSample> samples,
    List<SleepSession> sessions,
  ) => [
    for (final sample in samples)
      if (sessions.any(
        (session) => inSampleWindow(
          sample.sampledAt,
          session.startedAt,
          session.endedAt,
        ),
      ))
        sample,
  ];

  HealthSample? _latest(List<HealthSample> samples) {
    HealthSample? latest;
    for (final sample in samples) {
      if (latest == null || sample.sampledAt.isAfter(latest.sampledAt)) {
        latest = sample;
      }
    }
    return latest;
  }

  RecoveryContributor _contributor(double? value, Iterable<double?> history) {
    final values = history.whereType<double>().toList();
    final baseline = values.length >= minBaselineNights ? _mean(values) : null;
    return RecoveryContributor(
      value: value,
      delta: value != null && baseline != null ? value - baseline : null,
    );
  }

  double? _mean(Iterable<double> values) {
    var sum = 0.0;
    var count = 0;
    for (final value in values) {
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }
}
