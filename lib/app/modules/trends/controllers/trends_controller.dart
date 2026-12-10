import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';

/// The three metric rows this module owns.
enum TrendsMetric {
  recovery('Recovery'),
  sleep('Sleep'),
  stress('Stress');

  const TrendsMetric(this.label);

  final String label;
}

/// The Pen state the screen shows, derived from the selection, the load state
/// and the loaded data.
enum TrendsScreenState {
  recoveryDay,
  recoveryWeek,
  recoveryMonth,
  recoverySixMonths,
  sleepDay,
  sleepWeek,
  sleepMonth,
  sleepSixMonths,
  sleepStagesPartial,
  stressDay,
  stressWeek,
  stressMonth,
  stressSixMonths,
  loading,
  failed,
  notConfigured,
}

final _dayLabelFormat = DateFormat('EEE d MMM');
final _monthDayFormat = DateFormat('MMM d');

/// Controller for Trends · Recovery, Sleep and Stress.
class TrendsController extends GetxController {
  TrendsController(this._service, {String Function()? today})
    : _today = today ?? todayDayKey {
    dayKey.value = _today();
  }

  final TrendsService _service;
  final String Function() _today;

  final metric = TrendsMetric.recovery.obs;
  final period = TrendPeriod.day.obs;
  final dayKey = ''.obs;
  final status = LoadStatus.loading.obs;

  final recoveryDay = Rxn<RecoveryDaySummary>();
  final recoveryTrend = Rxn<RecoveryTrendSummary>();
  final sleepDay = Rxn<SleepDaySummary>();
  final sleepTrend = Rxn<SleepTrendSummary>();
  final stressDay = Rxn<StressDaySummary>();
  final stressTrend = Rxn<StressTrendSummary>();

  int _request = 0;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final request = ++_request;
    status.value = LoadStatus.loading;
    final selectedMetric = metric.value;
    final selectedPeriod = period.value;
    final selectedDay = dayKey.value;
    try {
      switch (selectedMetric) {
        case TrendsMetric.recovery:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.recoveryDay(selectedDay);
            if (request != _request) return;
            recoveryDay.value = data;
            recoveryTrend.value = null;
          } else {
            final data = await _service.recoveryTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            recoveryTrend.value = data;
            recoveryDay.value = null;
          }
        case TrendsMetric.sleep:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.sleepDay(selectedDay);
            if (request != _request) return;
            sleepDay.value = data;
            sleepTrend.value = null;
          } else {
            final data = await _service.sleepTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            sleepTrend.value = data;
            sleepDay.value = null;
          }
        case TrendsMetric.stress:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.stressDay(selectedDay);
            if (request != _request) return;
            stressDay.value = data;
            stressTrend.value = null;
          } else {
            final data = await _service.stressTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            stressTrend.value = data;
            stressDay.value = null;
          }
      }
      if (request != _request) return;
      status.value = LoadStatus.ready;
    } on ApiNotConfigured {
      if (request == _request) status.value = LoadStatus.notConfigured;
    } catch (_) {
      if (request == _request) status.value = LoadStatus.failed;
    }
  }

  Future<void> retry() => load();

  Future<void> selectMetric(TrendsMetric value) async {
    if (metric.value == value) return;
    metric.value = value;
    await load();
  }

  Future<void> selectPeriod(TrendPeriod value) async {
    if (period.value == value) return;
    period.value = value;
    await load();
  }

  Future<void> selectDay(String value) async {
    if (dayKey.value == value) return;
    dayKey.value = value;
    await load();
  }

  TrendsScreenState get screenState {
    switch (status.value) {
      case LoadStatus.loading:
        return TrendsScreenState.loading;
      case LoadStatus.failed:
        return TrendsScreenState.failed;
      case LoadStatus.notConfigured:
        return TrendsScreenState.notConfigured;
      case LoadStatus.ready:
        break;
    }
    switch (metric.value) {
      case TrendsMetric.recovery:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.recoveryDay,
          TrendPeriod.week => TrendsScreenState.recoveryWeek,
          TrendPeriod.month => TrendsScreenState.recoveryMonth,
          TrendPeriod.sixMonths => TrendsScreenState.recoverySixMonths,
        };
      case TrendsMetric.sleep:
        if (period.value == TrendPeriod.day) {
          return sleepDay.value?.stagesTruncated ?? false
              ? TrendsScreenState.sleepStagesPartial
              : TrendsScreenState.sleepDay;
        }
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.sleepDay,
          TrendPeriod.week => TrendsScreenState.sleepWeek,
          TrendPeriod.month => TrendsScreenState.sleepMonth,
          TrendPeriod.sixMonths => TrendsScreenState.sleepSixMonths,
        };
      case TrendsMetric.stress:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.stressDay,
          TrendPeriod.week => TrendsScreenState.stressWeek,
          TrendPeriod.month => TrendsScreenState.stressMonth,
          TrendPeriod.sixMonths => TrendsScreenState.stressSixMonths,
        };
    }
  }

  String get metricLabel => metric.value.label;

  String get periodLabel => switch (period.value) {
    TrendPeriod.day => 'Day',
    TrendPeriod.week => 'W',
    TrendPeriod.month => 'M',
    TrendPeriod.sixMonths => '6M',
  };

  String get averageCaption => switch (period.value) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
  };

  String get dayHeading {
    final label = _dayLabelFormat
        .format(dayKeyToDate(dayKey.value))
        .toUpperCase();
    return dayKey.value == _today() ? 'TODAY · $label' : label;
  }

  String get rangeLabel {
    final (from, to) = switch (metric.value) {
      TrendsMetric.recovery => (
        recoveryTrend.value?.fromDayKey,
        recoveryTrend.value?.toDayKey,
      ),
      TrendsMetric.sleep => (
        sleepTrend.value?.fromDayKey,
        sleepTrend.value?.toDayKey,
      ),
      TrendsMetric.stress => (
        stressTrend.value?.fromDayKey,
        stressTrend.value?.toDayKey,
      ),
    };
    if (from == null || to == null) return '';
    return '${_monthDay(from)} – ${_monthDay(to)}';
  }

  // Recovery day.

  String get recoveryValueText => _intText(recoveryDay.value?.readiness);

  String get recoveryVerdictText => recoveryDay.value?.verdict?.label ?? '';

  String get recoveryBaselineText {
    final average = recoveryDay.value?.baselineAverage;
    return average == null ? '—' : '${average.round()} avg';
  }

  String get recoveryTodayText {
    final readiness = recoveryDay.value?.readiness;
    return readiness == null ? '—' : '$readiness today';
  }

  String get recoveryStatusText {
    final summary = recoveryDay.value;
    final status = summary?.status;
    if (summary == null || status == null) return '';
    return switch (status) {
      ReadinessStatus.scored =>
        'Scored over ${summary.nightsScored ?? '—'} nights · '
            '${summary.flags.isEmpty ? 'no flags' : summary.flags.join(', ')}',
      ReadinessStatus.calibrating =>
        'Calibrating · ${summary.baselineNights} of 14 nights',
      ReadinessStatus.noBaseline => 'No usable HRV baseline yet',
      ReadinessStatus.noData => 'No overnight HRV data',
    };
  }

  String get hrvValueText => _withUnit(recoveryDay.value?.hrv.value, 'ms');

  String get hrvDeltaText => _deltaText(recoveryDay.value?.hrv.delta);

  String get restingHrValueText =>
      _withUnit(recoveryDay.value?.restingHr.value, 'bpm');

  String get restingHrDeltaText =>
      _deltaText(recoveryDay.value?.restingHr.delta);

  String get breathValueText =>
      _withUnit(recoveryDay.value?.breath.value, 'rpm');

  String get breathDeltaText => _deltaText(recoveryDay.value?.breath.delta);

  String get sleepValueText =>
      _withUnit(recoveryDay.value?.sleep.value, '%', space: false);

  String get sleepDeltaText => _deltaText(recoveryDay.value?.sleep.delta);

  String get recoveryNote {
    if (period.value == TrendPeriod.day) return 'you today';
    final trend = recoveryTrend.value;
    if (trend == null) return '';
    return switch (period.value) {
      TrendPeriod.week => '${trend.fairDays + trend.lowDays} days off normal',
      TrendPeriod.month => '${trend.goodDays} good days',
      _ => '',
    };
  }

  // Recovery ranges.

  String get recoveryAverageText => _number(recoveryTrend.value?.average, 0);

  String get recoveryTodayValueText => _intText(recoveryTrend.value?.today);

  String get recoveryGoodText => _countText(recoveryTrend.value?.goodDays);

  String get recoveryFairText => _countText(recoveryTrend.value?.fairDays);

  String get recoveryLowText => _countText(recoveryTrend.value?.lowDays);

  // Sleep day.

  String get sleepScoreText => _intText(sleepDay.value?.score);

  String get sleepTotalText => _durationText(sleepDay.value?.totalMins);

  String get sleepDurationCaption {
    final summary = sleepDay.value;
    if (summary == null) return '—';
    if (summary.stagesTruncated) return 'partial stages';
    final efficiency = summary.efficiencyPct;
    return efficiency == null ? '—' : '$efficiency% efficient';
  }

  String get sleepNote {
    final summary = sleepDay.value;
    if (summary == null) return '';
    if (summary.stagesTruncated) return 'timeline cut short';
    final wakes = summary.wakeEvents;
    return wakes == null ? '' : 'woke $wakes times';
  }

  String get sleepStartText => _timeText(sleepDay.value?.startedAt);

  String get sleepEndText => _timeText(sleepDay.value?.endedAt);

  String get sleepLightText => _durationText(sleepDay.value?.lightMins);

  String get sleepRemText => _durationText(sleepDay.value?.remMins);

  String get sleepDeepText => _durationText(sleepDay.value?.deepMins);

  String get sleepAwakeText => _durationText(sleepDay.value?.awakeMins);

  String get sleepInBedText => _durationText(sleepDay.value?.inBedMins);

  String get sleepEfficiencyText {
    final efficiency = sleepDay.value?.efficiencyPct;
    return efficiency == null ? '—' : '$efficiency%';
  }

  String get sleepWokeText {
    final wakes = sleepDay.value?.wakeEvents;
    return wakes == null ? '—' : '$wakes times';
  }

  String get sleepNapsText => sleepDay.value?.naps.toString() ?? '—';

  String get sleepStressText {
    final stress = sleepDay.value?.sleepStress;
    if (stress == null || !stress.hasData) return '—';
    return '${stress.highPercent}% · ${_zoneWord(stress.zone)}';
  }

  String get sleepVsPriorText {
    final delta = sleepDay.value?.vsPrior30AsleepMins;
    return delta == null ? '—' : '${_signedInt(delta)}m asleep';
  }

  String get sleepStagesNote => (sleepDay.value?.stagesTruncated ?? false)
      ? 'Strap sent part of the timeline.'
      : '';

  String get sleepStageTotalsNote => (sleepDay.value?.stagesTruncated ?? false)
      ? 'Stage totals may be low.'
      : '';

  List<SleepStagePoint> get sleepStages => sleepDay.value?.stages ?? const [];

  // Sleep ranges.

  String get sleepAverageText => _number(sleepTrend.value?.averageScore, 0);

  String get sleepTodayValueText => _intText(sleepTrend.value?.today);

  String get sleepAverageAsleepText =>
      _durationText(sleepTrend.value?.averageAsleepMins);

  String get sleepAverageEfficiencyText {
    final efficiency = sleepTrend.value?.averageEfficiencyPct;
    return efficiency == null ? '—' : '$efficiency%';
  }

  String get sleepShortNightsText => _countText(sleepTrend.value?.shortNights);

  // Stress day.

  String get stressValueText => _number(stressDay.value?.average, 1);

  String get stressZoneText => _zoneLabel(
    stressDay.value?.average == null
        ? null
        : stressZoneOf(stressDay.value!.average!),
  );

  String get stressLatestText {
    final at = stressDay.value?.latestAt;
    return at == null ? '' : 'latest ${formatChartTime(at)}';
  }

  String get stressNote {
    final average = stressDay.value?.average;
    if (average == null) return '';
    return stressZoneOf(average) == StressZone.low ? 'calm day' : '';
  }

  List<StressHourPoint> get stressHours => stressDay.value?.hours ?? const [];

  String get stressDuringSleepText {
    final split = stressDay.value?.duringSleep;
    if (split == null || !split.hasData) return '—';
    return '${_number(split.average, 0)} · ${_zoneWord(split.zone)}';
  }

  String get stressDuringSleepSplitText {
    final split = stressDay.value?.duringSleep;
    if (split == null || !split.hasData) return '';
    return 'Low ${split.percentIn(StressZone.low)} · '
        'Med ${split.percentIn(StressZone.medium)} · '
        'High ${split.percentIn(StressZone.high)}';
  }

  String get stressWholeDayLowText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.low);

  String get stressWholeDayMediumText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.medium);

  String get stressWholeDayHighText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.high);

  SleepSession? get stressSleep => stressDay.value?.sleep;

  // Stress ranges.

  String get stressAverageText => _number(stressTrend.value?.average, 1);

  String get stressTodayValueText => _number(stressTrend.value?.today, 1);

  String get stressLowText => _countText(stressTrend.value?.lowDays);

  String get stressMediumText => _countText(stressTrend.value?.mediumDays);

  String get stressHighText => _countText(stressTrend.value?.highDays);

  String _monthDay(String dayKey) =>
      _monthDayFormat.format(dayKeyToDate(dayKey)).toUpperCase();

  String _timeText(DateTime? value) =>
      value == null ? '—' : formatChartTime(value);

  String _minutesText(StressZoneBreakdown? split, StressZone zone) {
    if (split == null || !split.hasData) return '—';
    return _durationText(split.minutesIn(zone));
  }

  String _durationText(int? mins) {
    if (mins == null) return '—';
    if (mins < 60) return '${mins}m';
    return '${mins ~/ 60}h ${mins % 60}m';
  }

  String _intText(int? value) => value?.toString() ?? '—';

  String _countText(int? value) => value?.toString() ?? '—';

  String _withUnit(double? value, String unit, {bool space = true}) {
    if (value == null) return '—';
    return '${_number(value, 1)}${space ? ' ' : ''}$unit';
  }

  String _number(double? value, int decimals) {
    if (value == null) return '—';
    if (decimals == 0) return value.round().toString();
    final text = value.toStringAsFixed(decimals);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  String _deltaText(double? delta) {
    if (delta == null) return '';
    final rounded = double.parse(delta.toStringAsFixed(1));
    if (rounded == 0) return '0';
    final sign = rounded > 0 ? '+' : '−';
    return '$sign${_number(rounded.abs(), 1)}';
  }

  String _signedInt(int value) {
    if (value == 0) return '0';
    return '${value > 0 ? '+' : '−'}${value.abs()}';
  }

  String _zoneWord(StressZone? zone) => switch (zone) {
    StressZone.low => 'low',
    StressZone.medium => 'medium',
    StressZone.high => 'high',
    null => '',
  };

  String _zoneLabel(StressZone? zone) => switch (zone) {
    StressZone.low => 'LOW',
    StressZone.medium => 'MED',
    StressZone.high => 'HIGH',
    null => '',
  };
}
