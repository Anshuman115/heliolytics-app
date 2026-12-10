import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/strap_readiness.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';

/// The Recovery page state drawn in Pen (`day-details/t3-recovery`).
enum RecoveryState {
  loading,
  scored,
  calibrating,
  noBaseline,
  noHrv,
  nothingStored,
  error,
}

/// The Strap's read block state drawn in Pen (`recovery-strap-s-read`).
enum StrapReadState { loading, both, estimateOnly, noneToday }

/// One contributor row of the shared Recovery frame: the fixed label, the
/// value with its unit and the delta from the 30-day baseline.
class ContributorRead {
  const ContributorRead({required this.label, this.value, this.delta});

  final String label;
  final String? value;
  final String? delta;
}

/// One raw signal row shown when our score is withheld.
class RawSignalRead {
  const RawSignalRead({required this.label, required this.value});

  final String label;
  final String value;
}

/// The Strap's read card: the strap's own score, its four sub-scores and the
/// sleep HRV and RHR foot line. Never combined with our score.
class StrapReadView {
  const StrapReadView({required this.score, required this.scores, this.foot});

  final int score;
  final List<StrapScoreRead> scores;
  final String? foot;
}

/// One strap sub-score row of the Strap's read card.
class StrapScoreRead {
  const StrapScoreRead({required this.label, this.value});

  final String label;
  final String? value;
}

/// State for the Recovery page of one day: our score and contributors, the
/// 30-day baseline, and the strap's own readiness beside them.
class RecoveryController extends GetxController {
  RecoveryController(this._metrics, {String? dayKey})
    : dayKey = dayKey ?? todayDayKey();

  final DailyMetricsService _metrics;

  /// The day this page shows.
  final String dayKey;

  final status = LoadStatus.loading.obs;
  final day = Rxn<DayMetric>();

  static const int calibrationNights = 14;

  static const List<String> _contributorNames = [
    'hrv',
    'sleeping_hr',
    'resp_rate',
    'sleep',
  ];

  static const Map<String, String> _contributorLabels = {
    'hrv': 'HRV',
    'sleeping_hr': 'Resting HR',
    'resp_rate': 'Breath',
    'sleep': 'Sleep',
  };

  static const Map<String, String> _contributorUnits = {
    'hrv': 'ms',
    'sleeping_hr': 'bpm',
  };

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Reads the day. A refresh keeps the values already on screen, so a
  /// loading request never replaces an existing strap estimate with null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    try {
      day.value = await _metrics.fetchDay(dayKey);
      status.value = LoadStatus.ready;
    } on ApiNotConfigured {
      status.value = LoadStatus.notConfigured;
    } catch (_) {
      status.value = LoadStatus.failed;
    }
  }

  /// The Recovery page state. A refresh of loaded data keeps showing that
  /// data; the loading state belongs to the first request.
  RecoveryState get state {
    if (status.value == LoadStatus.loading) {
      return day.value == null ? RecoveryState.loading : _dayState;
    }
    if (status.value != LoadStatus.ready) return RecoveryState.error;
    return _dayState;
  }

  RecoveryState get _dayState {
    final components = day.value?.readinessComponents;
    if (day.value == null || components == null) {
      return RecoveryState.nothingStored;
    }
    return switch (components.status) {
      ReadinessStatus.scored =>
        day.value!.readiness == null
            ? RecoveryState.noHrv
            : RecoveryState.scored,
      ReadinessStatus.calibrating => RecoveryState.calibrating,
      ReadinessStatus.noBaseline => RecoveryState.noBaseline,
      ReadinessStatus.noData => RecoveryState.noHrv,
    };
  }

  /// The Strap's read block state, from the same day object.
  StrapReadState get strapState {
    if (status.value == LoadStatus.loading && day.value == null) {
      return StrapReadState.loading;
    }
    if (day.value?.strapReadiness == null) return StrapReadState.noneToday;
    return day.value!.readiness != null
        ? StrapReadState.both
        : StrapReadState.estimateOnly;
  }

  /// The selected day as `Mon 30 Nov`.
  String get dayLabel => DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));

  /// The big number: our score, or the word that replaces it.
  String? get heroValue => switch (state) {
    RecoveryState.loading => null,
    RecoveryState.scored => day.value?.readiness?.toString(),
    RecoveryState.calibrating => 'Learning',
    RecoveryState.noBaseline => 'No baseline',
    RecoveryState.noHrv => 'No HRV',
    RecoveryState.nothingStored => 'Nothing stored',
    RecoveryState.error => '—',
  };

  String? get verdictLabel =>
      state == RecoveryState.scored ? day.value?.verdict?.label : null;

  /// The handwritten note, one per state from the fixed rules.
  String? get note => switch (state) {
    RecoveryState.loading => null,
    RecoveryState.scored =>
      day.value?.readinessBand == ReadinessBand.low
          ? 'body is fighting'
          : 'sleep carried you',
    RecoveryState.calibrating => 'learning you',
    RecoveryState.noBaseline => 'no baseline to compare',
    RecoveryState.noHrv => 'check the strap fit',
    RecoveryState.nothingStored => 'No metrics for this day.',
    RecoveryState.error => 'check your connection',
  };

  /// The four contributor rows the frame draws, in Pen order. Rows whose
  /// input is missing stay in place with no value.
  List<ContributorRead> get contributors {
    if (state != RecoveryState.scored) return const [];
    final components =
        day.value?.readinessComponents?.contributors ??
        const <ReadinessContributor>[];
    return [
      for (final name in _contributorNames)
        ContributorRead(
          label: _contributorLabels[name]!,
          value: _contributorValue(name, _component(name, components)?.value),
          delta: _signedDelta(_component(name, components)?.delta),
        ),
    ];
  }

  /// The raw signals shown instead of contributors while our score is
  /// withheld.
  List<RawSignalRead> get rawSignals {
    if (!_showsRawSignals) return const [];
    final current = day.value;
    return [
      RawSignalRead(label: 'HRV', value: _withUnit(current?.hrvRmssd, 'ms')),
      RawSignalRead(
        label: 'Resting HR',
        value: _withUnit(current?.restingHr, 'bpm'),
      ),
      RawSignalRead(label: 'Breath', value: _decimal(current?.respRate)),
      RawSignalRead(label: 'Sleep', value: _sleepSignal(current)),
    ];
  }

  bool get _showsRawSignals => switch (state) {
    RecoveryState.calibrating ||
    RecoveryState.noBaseline ||
    RecoveryState.noHrv => true,
    _ => false,
  };

  bool get _showsBaseline =>
      state == RecoveryState.scored || state == RecoveryState.noHrv;

  int? get baselineAverage =>
      _showsBaseline ? day.value?.recoveryBaseline?.average : null;

  int? get baselineNightsScored =>
      _showsBaseline ? day.value?.recoveryBaseline?.nightsScored : null;

  String? get baselineAverageText =>
      baselineAverage == null ? null : '$baselineAverage avg';

  String? get baselineCenterText =>
      baselineAverage == null ? null : 'Baseline $baselineAverage';

  String? get baselineNightsText {
    final nights = baselineNightsScored;
    if (nights == null) return null;
    return state == RecoveryState.noHrv
        ? '$nights nights'
        : '$nights nights scored.';
  }

  String get todayText => 'Today ${day.value?.readiness?.toString() ?? '—'}';

  /// `6 of 14` on the Learning chip; null outside calibration.
  String? get learningDaysText {
    if (state != RecoveryState.calibrating) return null;
    final nights = day.value?.readinessComponents?.baselineNights;
    return nights == null ? null : '$nights of $calibrationNights';
  }

  /// The strap's own reading; null when the strap recorded nothing.
  StrapReadView? get strapRead {
    final strap = day.value?.strapReadiness;
    if (strap == null) return null;
    return StrapReadView(
      score: strap.score,
      scores: [
        StrapScoreRead(label: 'HRV', value: _count(strap.components?.hrv)),
        StrapScoreRead(
          label: 'Skin temp',
          value: _count(strap.components?.skinTemp),
        ),
        StrapScoreRead(
          label: 'Resting HR',
          value: _count(strap.components?.restingHr),
        ),
        StrapScoreRead(
          label: 'Breathing',
          value: _count(strap.components?.breathing),
        ),
      ],
      foot: _strapFoot(strap),
    );
  }

  ReadinessContributor? _component(
    String name,
    List<ReadinessContributor> all,
  ) {
    for (final item in all) {
      if (item.name == name) return item;
    }
    return null;
  }

  String? _contributorValue(String name, double? value) {
    if (value == null) return null;
    final unit = _contributorUnits[name];
    final text = _trim(value);
    return unit == null ? text : '$text $unit';
  }

  String? _count(int? value) => value?.toString();

  String _withUnit(double? value, String unit) =>
      value == null ? '—' : '${_trim(value)} $unit';

  String _decimal(double? value) => value == null ? '—' : _trim(value);

  String _sleepSignal(DayMetric? day) {
    final minutes = day?.sleepMins;
    if (minutes != null) return _duration(minutes);
    return day?.sleepScore?.toString() ?? '—';
  }

  static String? _strapFoot(StrapReadiness strap) {
    final parts = [
      if (strap.sleepHrvMs != null) 'Sleep HRV ${strap.sleepHrvMs} ms',
      if (strap.sleepRhrBpm != null) 'RHR ${strap.sleepRhrBpm}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// `7h 12m`, with the minutes always two digits.
  static String _duration(int minutes) {
    final hours = minutes ~/ 60;
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return '${hours}h ${rest}m';
  }

  /// `52`, `14.2`: one decimal at most, no trailing `.0`.
  static String _trim(double value) {
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }

  /// `+6`, `−3`, `+0.1`; `0` for no change.
  static String? _signedDelta(double? delta) {
    if (delta == null) return null;
    if (delta == 0) return '0';
    final text = _trim(delta.abs());
    return delta > 0 ? '+$text' : '−$text';
  }
}
