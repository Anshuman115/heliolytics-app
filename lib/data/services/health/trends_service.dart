import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/utils/sample_window.dart';
import 'package:heliolytics/core/utils/sleep_thresholds.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/models/year_trend.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';

/// Data for the Trends rows in tickets 029 to 031 and 045.
///
/// Every value comes from routes the server already serves: daily metrics for
/// the day and range values, compact series for stress readings, sleep days
/// for the stage timeline, heart rate for the load zones and activities for
/// the calories rows. Nothing falls back to a fixture; a failed route is
/// reported to the screen as an error, except where a method says one of its
/// secondary reads stays empty.
class TrendsService {
  TrendsService({
    required DailyMetricsService dailyMetrics,
    required MetricSeriesService series,
    required SleepService sleep,
    required ActivitiesService activities,
  }) : _dailyMetrics = dailyMetrics,
       _series = series,
       _sleep = sleep,
       _activities = activities;

  /// Baseline and comparison window, today excluded.
  static const int priorDays = DailyMetricsService.historyDays;

  /// The six-month chart folds its days into this many bars.
  static const int sixMonthBuckets = 12;

  final DailyMetricsService _dailyMetrics;
  final MetricSeriesService _series;
  final SleepService _sleep;
  final ActivitiesService _activities;

  /// The Recovery day frame.
  ///
  /// The baseline and the contributor deltas are served on the daily-metrics
  /// day; the client never recomputes them. A missing served field stays null.
  Future<RecoveryDaySummary> recoveryDay(String dayKey) async {
    final day = await _dailyMetrics.fetchDay(dayKey);
    final components =
        day?.readinessComponents?.contributors ??
        const <ReadinessContributor>[];
    final served = <String, ReadinessContributor>{
      for (final component in components) component.name: component,
    };
    final contributors = <String, RecoveryContributor>{
      for (final entry in served.entries)
        entry.key: RecoveryContributor(
          value: entry.value.value,
          delta: entry.value.delta,
        ),
    };
    // The frame prints the day's own reading in its fixed unit beside the
    // served delta.
    contributors['hrv'] = RecoveryContributor(
      value: day?.hrvRmssd,
      delta: served['hrv']?.delta,
    );
    contributors['sleeping_hr'] = RecoveryContributor(
      value: day?.restingHr,
      delta: served['sleeping_hr']?.delta,
    );
    contributors['resp_rate'] = RecoveryContributor(
      value: day?.respRate,
      delta: served['resp_rate']?.delta,
    );
    contributors['sleep'] = RecoveryContributor(
      value: day?.sleepScore?.toDouble(),
      delta: served['sleep']?.delta,
    );

    return RecoveryDaySummary(
      dayKey: dayKey,
      readiness: day?.readiness,
      verdict: day?.verdict,
      status: day?.readinessComponents?.status,
      baselineNights: day?.readinessComponents?.baselineNights ?? 0,
      flags: day?.readinessComponents?.flags ?? const [],
      baselineAverage: day?.recoveryBaseline?.average?.toDouble(),
      nightsScored:
          day?.recoveryBaseline?.nightsScored ??
          day?.readinessComponents?.baselineNights,
      contributors: contributors,
      strapReadiness: day?.strapReadiness,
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
      bands: period == TrendPeriod.sixMonths
          ? const []
          : [
              for (var index = 0; index < period.days; index++)
                byKey[shiftDayKey(from, index)]?.readinessBand,
            ],
      points: _points(
        from: from,
        period: period,
        byKey: byKey,
        valueOf: (day) => day?.readiness?.toDouble(),
      ),
    );
  }

  /// The year frame of one metric.
  ///
  /// [metricId] is the year trend route's id for the metric (`readiness`,
  /// `sleepScore`, `stressAvg`, `hrv` or `restingHr`). The weekly averages come
  /// from that route; the TODAY chip reads today's value of the same metric
  /// from daily metrics. [now] fixes today for tests.
  ///
  /// [to] pages back to the year ending that day. A past year has no TODAY
  /// chip, so its summary leaves `today` empty and reads no daily metrics.
  Future<YearTrendSummary> metricYear(
    String metricId, {
    DateTime? now,
    String? to,
  }) async {
    if (to != null) {
      return YearTrendSummary(
        trend: await _series.fetchYearTrend(metricId, to: to),
      );
    }
    final todayKey = todayDayKey(now: now);
    final trendFuture = _series.fetchYearTrend(metricId);
    final todayDay = await _dailyMetrics.fetchDay(todayKey);
    final today = switch (metricId) {
      'readiness' => todayDay?.readiness,
      'sleepScore' => todayDay?.sleepScore,
      'stressAvg' => todayDay?.stressAvg,
      'hrv' => todayDay?.hrvRmssd,
      'restingHr' => todayDay?.restingHr,
      _ => null,
    };
    return YearTrendSummary(trend: await trendFuture, today: today?.round());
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
            (day) =>
                day.sleepMins != null &&
                day.sleepMins! < shortSleepWarningMinutes,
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

  /// The night's wake count: the counted wakes the server sends when present,
  /// otherwise the awake stages. The stage count is null when the timeline is
  /// missing or truncated, because a count from it would be wrong.
  static int? wakeEventsOf(SleepSession? session) {
    if (session == null) return null;
    final served = session.wakes;
    if (served != null) return served;
    final stages = session.stages;
    if (session.stagesTruncated || stages.isEmpty) return null;
    return stages.where((stage) => stage.kind == SleepStageKind.awake).length;
  }

  /// The night from its session alone, without the 30-day comparison and the
  /// sleep stress. It shares [sleepDay]'s own request for the session, so a
  /// page can draw it first. Null when the night has no main session.
  Future<SleepDaySummary?> sleepSession(String dayKey) async {
    final sleepDay = await _sleep.fetchDay(dayKey);
    final main = sleepDay?.main;
    if (sleepDay == null || main == null) return null;
    return SleepDaySummary(
      dayKey: dayKey,
      score: main.score,
      totalMins: main.totalMins,
      awakeMins: main.stagesTruncated ? null : main.wakeMins,
      wakeEvents: wakeEventsOf(main),
      naps: sleepDay.naps.length,
      napSessions: sleepDay.naps,
      mainSession: main,
      deepMins: main.deepMins,
      remMins: main.remMins,
      lightMins: main.lightMins,
      startedAt: main.startedAt,
      endedAt: main.endedAt,
      stagesTruncated: main.stagesTruncated,
      stages: main.stages,
      sleepStress: const StressZoneBreakdown.empty(),
    );
  }

  /// The Sleep day and Stages partial frames.
  ///
  /// Only the night's sleep read can fail it. A failed daily-metrics range
  /// leaves the comparisons empty, and a failed stress series leaves the
  /// sleep stress empty.
  Future<SleepDaySummary> sleepDay(String dayKey) async {
    final daysFuture = _orEmpty(
      _dailyMetrics.fetchRange(
        from: shiftDayKey(dayKey, -priorDays),
        to: dayKey,
      ),
      'Sleep day daily metrics',
    );
    final sleepFuture = _sleep.fetchDay(dayKey);
    final stressFuture = _orEmpty(
      _stressAround(dayKey),
      'Sleep day stress series',
    );

    final sleepDay = await sleepFuture;
    final days = await daysFuture;
    final stress = await stressFuture;

    final day = _findDay(days, dayKey);
    final main = sleepDay?.main;
    final sessions = <SleepSession>[if (main != null) main, ...?sleepDay?.naps];
    final stages = main?.stages ?? const <SleepStagePoint>[];
    final truncated = main?.stagesTruncated ?? false;

    final totalMins = day?.sleepMins ?? main?.totalMins;
    final score = day?.sleepScore ?? main?.score;
    final earlierDays = days.where((item) => item.dayKey.compareTo(dayKey) < 0);
    final priorAsleep = _mean(
      earlierDays.map((item) => item.sleepMins?.toDouble()).whereType<double>(),
    );
    final priorScore = _mean(
      earlierDays
          .map((item) => item.sleepScore?.toDouble())
          .whereType<double>(),
    );

    return SleepDaySummary(
      dayKey: dayKey,
      score: score,
      totalMins: totalMins,
      efficiencyPct: day?.sleepEfficiencyPct,
      inBedMins: day?.timeInBedMins,
      awakeMins: truncated ? null : day?.sleepWakeMins ?? main?.wakeMins,
      wakeEvents: wakeEventsOf(main),
      naps: sleepDay?.naps.length ?? 0,
      napSessions: sleepDay?.naps ?? const <SleepSession>[],
      mainSession: main,
      deepMins: day?.sleepDeepMins ?? main?.deepMins,
      remMins: day?.sleepRemMins ?? main?.remMins,
      lightMins: day?.sleepLightMins ?? main?.lightMins,
      startedAt: main?.startedAt,
      endedAt: main?.endedAt,
      stagesTruncated: truncated,
      stages: stages,
      sleepStress: StressZoneBreakdown.fromSamples(
        _samplesInSessions(stress, sessions),
      ),
      vsPrior30AsleepMins: totalMins != null && priorAsleep != null
          ? (totalMins - priorAsleep).round()
          : null,
      vsPrior30Score: score != null && priorScore != null
          ? (score - priorScore).round()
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
      halfHours: _halfHours(samples),
      wholeDay: StressZoneBreakdown.fromSamples(samples),
      duringSleep: StressZoneBreakdown.fromSamples(
        _samplesInSessions([...previousSamples, ...samples], sessions),
      ),
      sleep: main,
    );
  }

  /// The HRV day frame: the served RMSSD and the per-minute hrv samples.
  ///
  /// A failed minute series keeps the daily summary and sets
  /// [MetricDaySummary.seriesFailed].
  Future<MetricDaySummary> hrvDay(String dayKey) async {
    final dayFuture = _dailyMetrics.fetchDay(dayKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);
    final day = await dayFuture;
    var seriesFailed = false;
    var samples = const <HealthSample>[];
    try {
      samples = _ofSeries(await seriesFuture, HealthSeries.hrv);
    } catch (_) {
      seriesFailed = true;
    }
    return _daySummary(
      dayKey: dayKey,
      value: day?.hrvRmssd,
      samples: samples,
      hasDay: day != null,
      seriesFailed: seriesFailed,
    );
  }

  /// The HRV W, M and 6M frames, from the served daily RMSSD.
  Future<MetricTrendSummary> hrvTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.hrvRmssd,
  );

  /// The RHR day frame: today's resting heart rate, the 30-day mean and the
  /// move from it.
  Future<MetricDaySummary> rhrDay(String dayKey) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final days = await _dailyMetrics.fetchRange(from: from, to: dayKey);
    final day = _findDay(days, dayKey);
    final value = day?.restingHr;
    final baseline = _mean(
      days.map((day) => day.restingHr).whereType<double>(),
    );
    return MetricDaySummary(
      dayKey: dayKey,
      value: value,
      baseline: baseline,
      delta: value == null || baseline == null ? null : value - baseline,
      hasDay: day != null,
    );
  }

  /// The RHR W, M and 6M frames.
  Future<MetricTrendSummary> rhrTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.restingHr,
  );

  /// The Heart rate day frame: the latest reading, the served minute summary
  /// and the minute line. Heart rate has no range frame.
  Future<MetricDaySummary> heartRateDay(String dayKey) async {
    final day = await _series.fetchHrDetail(dayKey);
    final summary = day.minuteSummary;
    final samples = day.minuteSamples;
    final bpms = [for (final sample in samples) sample.bpm.toDouble()];
    return MetricDaySummary(
      dayKey: dayKey,
      value: day.latest?.bpm?.toDouble(),
      average: summary?.avgBpm?.toDouble() ?? _mean(bpms),
      min: summary?.minBpm?.toDouble() ?? _min(bpms),
      max: summary?.maxBpm?.toDouble() ?? _max(bpms),
      points: summary?.pointCount ?? samples.length,
      chart: [
        for (final sample in samples)
          TrendChartPoint(
            x: _minuteOfDay(sample.sampledAt),
            value: sample.bpm.toDouble(),
          ),
      ],
      latestAt: day.latest?.sampledAt,
    );
  }

  /// The SpO2 day frame: the served average and the series samples.
  Future<MetricDaySummary> spo2Day(String dayKey) async {
    final dayFuture = _dailyMetrics.fetchDay(dayKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);
    final day = await dayFuture;
    final samples = _ofSeries(await seriesFuture, HealthSeries.spo2);
    return _daySummary(
      dayKey: dayKey,
      value: day?.spo2Avg,
      samples: samples,
      hasDay: day != null,
    );
  }

  /// The SpO2 W, M and 6M frames.
  Future<MetricTrendSummary> spo2Trend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.spo2Avg,
  );

  /// The Breath day frame: the served respiratory rate and the series samples.
  Future<MetricDaySummary> breathDay(String dayKey) async {
    final dayFuture = _dailyMetrics.fetchDay(dayKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);
    final day = await dayFuture;
    final samples = _ofSeries(await seriesFuture, HealthSeries.resp);
    return _daySummary(
      dayKey: dayKey,
      value: day?.respRate,
      samples: samples,
      hasDay: day != null,
    );
  }

  /// The Breath W, M and 6M frames.
  Future<MetricTrendSummary> breathTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.respRate,
  );

  /// The Temp day frame: the served deviation, the 30-night baseline, the
  /// nights in range and the skin-temp minute series.
  ///
  /// The minute series comes from `skinTemp` packets, whose values are the
  /// deviation in degrees Celsius. A day without packets keeps its spread
  /// null.
  Future<TempDaySummary> tempDay(String dayKey) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final seriesFuture = _series.fetchSeriesForDay(dayKey);
    final days = await daysFuture;
    final samples = _ofSeries(await seriesFuture, HealthSeries.skinTemp);
    final day = _findDay(days, dayKey);

    final baseline = _mean([
      for (final entry in days)
        if (entry.skinTempDeviationC != null) entry.skinTempDeviationC!,
    ]);
    var nightsInRange = 0;
    var nights = 0;
    for (final entry in days) {
      final value = entry.skinTempDeviationC;
      if (value == null) continue;
      nights++;
      if (trendBand(BandedMetric.temp, value) == TrendBand.good) {
        nightsInRange++;
      }
    }

    return TempDaySummary(
      minute: _daySummary(
        dayKey: dayKey,
        value: day?.skinTempDeviationC,
        samples: samples,
        baseline: baseline,
        hasDay: day != null,
      ),
      nightsInRange: nights == 0 ? null : nightsInRange,
    );
  }

  /// The Temp W, M and 6M frames.
  Future<MetricTrendSummary> tempTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.skinTempDeviationC,
  );

  /// The Load day frame: the served load, its 30-day mean, the day's steps and
  /// the heart-rate zones it spent time in.
  ///
  /// The server gives a rest day a number, so a null load means the strap was
  /// not worn long enough to know: it is left out of the mean, never read as 0.
  /// The zone split uses the app's usual five zones from the day's minute heart
  /// rate.
  Future<LoadDaySummary> loadDay(String dayKey) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final heartRateFuture = _series.fetchHeartRateForDay(dayKey);
    final days = await daysFuture;
    final heartRate = await heartRateFuture;
    final day = _findDay(days, dayKey);

    final value = day?.trainingLoad;
    final baseline = _mean(
      days.map((entry) => entry.trainingLoad).whereType<double>(),
    );
    final zones = heartRate.isEmpty ? null : computeHrZones(heartRate);

    return LoadDaySummary(
      metric: MetricDaySummary(
        dayKey: dayKey,
        value: value,
        baseline: baseline,
        delta: value == null || baseline == null ? null : value - baseline,
      ),
      steps: day?.steps,
      zones1to3Sec: zones == null ? null : _zoneSeconds(zones, 1, 3),
      zones4to5Sec: zones == null ? null : _zoneSeconds(zones, 4, 5),
    );
  }

  /// The Load W, M and 6M frames.
  Future<MetricTrendSummary> loadTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.trainingLoad,
  );

  /// The Calories day frame: the served workout calories, its 30-day mean, the
  /// day's recorded workouts and the whole day's total.
  ///
  /// A null workout total means no workout and counts as 0. The day total is
  /// `dayCaloriesKcal` and is never replaced by the workout total.
  Future<CaloriesDaySummary> caloriesDay(String dayKey) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final activitiesFuture = _activities.fetchDay(dayKey);
    final days = await daysFuture;
    final activities = await activitiesFuture;
    final day = _findDay(days, dayKey);

    final value = day?.workoutCalories?.toDouble() ?? 0;
    final baseline = _mean([
      for (final entry in days) entry.workoutCalories?.toDouble() ?? 0,
    ]);

    return CaloriesDaySummary(
      metric: MetricDaySummary(
        dayKey: dayKey,
        value: value,
        baseline: baseline,
        delta: baseline == null ? null : value - baseline,
      ),
      workoutCount: day?.workoutCount ?? 0,
      dayTotalKcal: day?.dayCaloriesKcal,
      workouts: [
        for (final activity in activities)
          if (activity.kind == ActivityKind.workout &&
              activity.calories != null)
            WorkoutCalories(
              sportName: activity.title,
              kcal: activity.calories!,
            ),
      ],
    );
  }

  /// The Calories W, M and 6M frames.
  Future<MetricTrendSummary> caloriesTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.workoutCalories?.toDouble() ?? 0,
    dailyValueOf: (day) => day?.workoutCalories?.toDouble(),
  );

  /// The Avg HR day frame: the served day average, the 30-day mean, the day
  /// chip and the minute series.
  ///
  /// The series average, minimum and maximum come from the served minute
  /// summary, and from the minute samples when the server leaves it out.
  Future<AvgHrDaySummary> avgHrDay(String dayKey) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final detailFuture = _series.fetchHrDetail(dayKey);
    final days = await daysFuture;
    final detail = await detailFuture;
    final day = _findDay(days, dayKey);
    final summary = detail.minuteSummary;
    final samples = detail.minuteSamples;
    final bpms = [for (final sample in samples) sample.bpm.toDouble()];
    final mean = _mean(days.map((entry) => entry.avgHr).whereType<double>());
    return AvgHrDaySummary(
      metric: MetricDaySummary(
        dayKey: dayKey,
        value: day?.avgHr,
        average: summary?.avgBpm?.toDouble() ?? _mean(bpms),
        min: summary?.minBpm?.toDouble() ?? _min(bpms),
        max: summary?.maxBpm?.toDouble() ?? _max(bpms),
        points: summary?.pointCount ?? samples.length,
        chart: [
          for (final sample in samples)
            TrendChartPoint(
              x: _minuteOfDay(sample.sampledAt),
              value: sample.bpm.toDouble(),
            ),
        ],
        hasDay: day != null,
      ),
      chip: avgHrChip(day?.avgHr, mean),
      mean: mean,
    );
  }

  /// The Efficiency day frame: the served efficiency, its chip and the last
  /// night's rows.
  Future<SleepMetricDaySummary> efficiencyDay(String dayKey) => _sleepMetricDay(
    dayKey,
    (day) => day?.sleepEfficiencyPct?.toDouble(),
    chipOf: (day) => efficiencyChip(day?.sleepEfficiencyPct?.toDouble()),
  );

  /// The Sleep hrs day frame: the served sleep minutes, their 30-day mean, the
  /// score and the last night's rows.
  Future<SleepMetricDaySummary> sleepHrsDay(String dayKey) =>
      _sleepMetricDay(dayKey, (day) => day?.sleepMins?.toDouble());

  /// The Sleep hrs W, M and 6M frames, in minutes.
  Future<MetricTrendSummary> sleepHrsTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.sleepMins?.toDouble(),
  );

  /// The In bed day frame: the served time in bed, its 30-day mean and the
  /// last night's rows.
  Future<SleepMetricDaySummary> inBedDay(String dayKey) =>
      _sleepMetricDay(dayKey, (day) => day?.timeInBedMins?.toDouble());

  /// The In bed W, M and 6M frames, in minutes.
  Future<MetricTrendSummary> inBedTrend({
    required String dayKey,
    required TrendPeriod period,
  }) => _metricTrend(
    dayKey: dayKey,
    period: period,
    valueOf: (day) => day?.timeInBedMins?.toDouble(),
  );

  Future<SleepMetricDaySummary> _sleepMetricDay(
    String dayKey,
    double? Function(DayMetric? day) valueOf, {
    EfficiencyChip? Function(DayMetric? day)? chipOf,
  }) async {
    final from = shiftDayKey(dayKey, 1 - priorDays);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final sleepFuture = _sleep.fetchDay(dayKey);
    final days = await daysFuture;
    final sleepDay = await sleepFuture;
    final day = _findDay(days, dayKey);
    final main = sleepDay?.main;

    final value = valueOf(day);
    final baseline = _mean(
      [for (final entry in days) valueOf(entry)].whereType<double>(),
    );
    final deep = day?.sleepDeepMins ?? main?.deepMins;
    final rem = day?.sleepRemMins ?? main?.remMins;

    return SleepMetricDaySummary(
      metric: MetricDaySummary(
        dayKey: dayKey,
        value: value,
        baseline: baseline,
        delta: value == null || baseline == null ? null : value - baseline,
        hasDay: day != null,
      ),
      night: SleepNightRows(
        score: day?.sleepScore ?? main?.score,
        asleepMins: day?.sleepMins ?? main?.totalMins,
        awakeMins: day?.sleepWakeMins ?? main?.wakeMins,
        inBedMins: day?.timeInBedMins,
        deepPlusRemMins: deep == null || rem == null ? null : deep + rem,
        efficiencyPct: day?.sleepEfficiencyPct,
        lightsOutAt: main?.startedAt,
        wokeAt: main?.endedAt,
      ),
      chip: chipOf?.call(day),
    );
  }

  /// [read], or an empty list with the failure logged, for a part of a page
  /// that must not fail the rest.
  Future<List<T>> _orEmpty<T>(Future<List<T>> read, String what) async {
    try {
      return await read;
    } catch (error) {
      AppLogger.instance.log('$what failed', tag: 'trends', error: error);
      return <T>[];
    }
  }

  /// The stress readings of [dayKey] and the day before, which a night spans.
  /// Either failed series fails both, so no breakdown is built from half a
  /// night.
  Future<List<HealthSample>> _stressAround(String dayKey) async {
    final series = await Future.wait([
      _series.fetchSeriesForDay(shiftDayKey(dayKey, -1)),
      _series.fetchSeriesForDay(dayKey),
    ]);
    return _stressOnly([...series.first, ...series.last]);
  }

  int _zoneSeconds(HrZoneBreakdown zones, int first, int last) {
    var seconds = 0;
    for (final zone in zones.zones) {
      if (zone.index >= first && zone.index <= last) seconds += zone.seconds;
    }
    return seconds;
  }

  /// The HRV · SDNN frame: the served SDNN summary for the selected day, the
  /// SDNN series points and the RMSSD range beside them.
  Future<SdnnSummary> sdnn({
    required String dayKey,
    required TrendPeriod period,
  }) async {
    final from = period.fromDayKey(dayKey);
    final daysFuture = _dailyMetrics.fetchRange(from: from, to: dayKey);
    final seriesFuture = _series.fetchSeriesRange(from: from, to: dayKey);
    final days = await daysFuture;
    final byKey = _byDayKey(days);
    final sdnnByDay = <String, List<double>>{};
    for (final sample in _ofSeries(await seriesFuture, HealthSeries.sdnn)) {
      (sdnnByDay[sample.dayKey] ??= []).add(sample.value);
    }
    final sdnnValues = <String, double>{
      for (final entry in sdnnByDay.entries)
        if (entry.value.isNotEmpty) entry.key: _mean(entry.value)!,
    };
    return SdnnSummary(
      fromDayKey: from,
      toDayKey: dayKey,
      rmssd: _summaryFromDays(
        days: days,
        byKey: byKey,
        from: from,
        dayKey: dayKey,
        period: period,
        valueOf: (day) => day?.hrvRmssd,
      ),
      summary: byKey[dayKey]?.hrvSdnn,
      points: [
        for (var index = 0; index < period.days; index++)
          _pointFor(
            shiftDayKey(from, index),
            sdnnValues[shiftDayKey(from, index)],
          ),
      ],
    );
  }

  Future<MetricTrendSummary> _metricTrend({
    required String dayKey,
    required TrendPeriod period,
    required double? Function(DayMetric? day) valueOf,
    double? Function(DayMetric? day)? dailyValueOf,
  }) {
    final from = period.fromDayKey(dayKey);
    return _metricTrendAsync(
      dayKey: dayKey,
      period: period,
      from: from,
      valueOf: valueOf,
      dailyValueOf: dailyValueOf,
    );
  }

  Future<MetricTrendSummary> _metricTrendAsync({
    required String dayKey,
    required TrendPeriod period,
    required String from,
    required double? Function(DayMetric? day) valueOf,
    double? Function(DayMetric? day)? dailyValueOf,
  }) async {
    final days = await _dailyMetrics.fetchRange(from: from, to: dayKey);
    return _summaryFromDays(
      days: days,
      byKey: _byDayKey(days),
      from: from,
      dayKey: dayKey,
      period: period,
      valueOf: valueOf,
      dailyValueOf: dailyValueOf,
    );
  }

  MetricTrendSummary _summaryFromDays({
    required List<DayMetric> days,
    required Map<String, DayMetric> byKey,
    required String from,
    required String dayKey,
    required TrendPeriod period,
    required double? Function(DayMetric? day) valueOf,
    double? Function(DayMetric? day)? dailyValueOf,
  }) {
    final values = days.map((day) => valueOf(day)).whereType<double>().toList();
    final servedValueOf = dailyValueOf ?? valueOf;
    return MetricTrendSummary(
      fromDayKey: from,
      toDayKey: dayKey,
      today: valueOf(byKey[dayKey]),
      average: _mean(values),
      min: _min(values),
      max: _max(values),
      daysWithData: values.length,
      points: _points(
        from: from,
        period: period,
        byKey: byKey,
        valueOf: valueOf,
      ),
      dailyValues: [
        for (var index = 0; index < period.days; index++)
          servedValueOf(byKey[shiftDayKey(from, index)]),
      ],
    );
  }

  MetricDaySummary _daySummary({
    required String dayKey,
    double? value,
    required List<HealthSample> samples,
    double? baseline,
    double? delta,
    bool hasDay = true,
    bool seriesFailed = false,
  }) {
    final values = [for (final sample in samples) sample.value];
    return MetricDaySummary(
      dayKey: dayKey,
      value: value,
      average: _mean(values),
      min: _min(values),
      max: _max(values),
      points: samples.length,
      chart: [
        for (final sample in samples)
          TrendChartPoint(
            x: _minuteOfDay(sample.sampledAt),
            value: sample.value,
          ),
      ],
      baseline: baseline,
      delta: delta,
      hasDay: hasDay,
      seriesFailed: seriesFailed,
    );
  }

  List<HealthSample> _ofSeries(
    List<HealthSample> samples,
    HealthSeries series,
  ) {
    return [
      for (final sample in samples)
        if (sample.metric == series) sample,
    ];
  }

  double _minuteOfDay(DateTime instant) {
    final wall = istWallClock(instant);
    return (wall.hour * 60 + wall.minute + wall.second / 60).toDouble();
  }

  TrendPoint _pointFor(String dayKey, double? value) =>
      TrendPoint(fromDayKey: dayKey, toDayKey: dayKey, value: value);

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

  List<StressHourPoint> _halfHours(List<HealthSample> samples) {
    final buckets = <int, List<double>>{};
    for (final sample in samples) {
      final local = sample.sampledAt.toLocal();
      final halfHour = local.hour * 2 + (local.minute >= 30 ? 1 : 0);
      (buckets[halfHour] ??= []).add(sample.value);
    }
    return [
      for (var halfHour = 0; halfHour < 48; halfHour++)
        StressHourPoint(
          hour: halfHour,
          value: _mean(buckets[halfHour] ?? const <double>[]),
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

  double? _mean(Iterable<double> values) {
    var sum = 0.0;
    var count = 0;
    for (final value in values) {
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  double? _min(List<double> values) {
    if (values.isEmpty) return null;
    var value = values.first;
    for (final candidate in values) {
      if (candidate < value) value = candidate;
    }
    return value;
  }

  double? _max(List<double> values) {
    if (values.isEmpty) return null;
    var value = values.first;
    for (final candidate in values) {
      if (candidate > value) value = candidate;
    }
    return value;
  }
}
