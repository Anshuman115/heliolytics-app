import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

/// The Recovery page state drawn in OpenPencil (`day-details/t3-recovery`).
enum RecoveryState {
  loading,
  scored,
  calibrating,
  noBaseline,
  noHrv,
  nothingStored,
  error,
}

/// The Strap's read block state drawn in OpenPencil (`recovery-strap-s-read`).
enum StrapReadState { loading, both, estimateOnly, noneToday }

/// How a contributor's change moved the day's score.
enum ContributorTone { helps, even, holdsBack }

/// One contributor row of the shared Recovery frame: the wire name, the value,
/// the delta from the 30-day baseline and whether that delta helped. The view
/// supplies the label, the unit and the tone's colour.
class ContributorRead {
  const ContributorRead({
    required this.name,
    required this.tone,
    this.value,
    this.delta,
  });

  final String name;
  final String? value;
  final String? delta;
  final ContributorTone tone;
}

/// One raw signal row shown when our score is withheld: the wire name and the
/// formatted value. The view supplies the label and the unit.
class RawSignalRead {
  const RawSignalRead({required this.name, required this.value});

  final String name;
  final String value;
}

/// The Strap's read card: the strap's own score, its four sub-scores and the
/// two numbers of the foot line. Never combined with our score.
class StrapReadView {
  const StrapReadView({
    required this.score,
    required this.scores,
    this.sleepHrvMs,
    this.sleepRhrBpm,
  });

  final int score;
  final List<StrapScoreRead> scores;
  final int? sleepHrvMs;
  final int? sleepRhrBpm;
}

/// One strap sub-score row of the Strap's read card.
class StrapScoreRead {
  const StrapScoreRead({required this.name, this.value});

  final String name;
  final String? value;
}

/// State for the Recovery page of one day: our score and contributors, the
/// 30-day baseline, and the strap's own readiness beside them.
class RecoveryController extends GetxController {
  RecoveryController(
    this._metrics, {
    required NotesService notes,
    required SyncOrchestratorService sync,
    String? dayKey,
  }) : _notes = notes,
       _sync = sync,
       dayKey = dayKey ?? todayDayKey();

  final DailyMetricsService _metrics;
  final NotesService _notes;
  final SyncOrchestratorService _sync;

  /// The busy and failure state of "Sync now" and "Sync again".
  late final ManualSync manualSync = ManualSync(_sync);

  /// The day this page shows.
  final String dayKey;

  final status = LoadStatus.loading.obs;
  final day = Rxn<DayMetric>();

  /// The served handwritten note lines for [dayKey]. A failed fetch leaves
  /// them null and never fails the screen.
  final dayNotes = Rxn<DayNotes>();

  /// Slots of the two rows this page draws: the page without the strap block
  /// and the page with it.
  static const String recoverySlot = 'day-details.t3-recovery';
  static const String strapReadSlot = 'day-details.recovery-strap-s-read';

  static const int calibrationNights = 14;

  /// A delta smaller than this reads as no change. Owner decision
  /// 2026-12-10: a change under 0.5 is even and neither helps nor holds back.
  static const double evenDeltaBand = 0.5;

  /// Every contributor the page lists, in its fixed order.
  static const List<String> _contributorNames = [
    'hrv',
    'hrv_balance',
    'sleeping_hr',
    'resp_rate',
    'skin_temp',
    'sleep',
  ];

  /// The two contributors OpenPencil draws no row for. They are listed only
  /// when the server sends a value for them.
  static const Set<String> _servedOnlyNames = {'hrv_balance', 'skin_temp'};

  /// The five contributors OpenPencil draws a chip for, in its order.
  static const List<String> _flagNames = [
    'hrv',
    'sleeping_hr',
    'resp_rate',
    'skin_temp',
    'sleep',
  ];

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Reads the day and its served note lines. A refresh keeps the values
  /// already on screen, so a loading request never replaces an existing strap
  /// estimate or note with null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final notes = _fetchNotes();
    try {
      day.value = await _metrics.fetchDay(dayKey);
      status.value = LoadStatus.ready;
    } catch (_) {
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  /// Connects the strap, then reloads the day whatever the run reports.
  Future<void> syncNow() => manualSync.run(load);

  /// Fetches the day's note lines. A failed fetch logs and leaves the last
  /// lines in place, so the screen still loads without a note.
  Future<void> _fetchNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Recovery notes failed',
        tag: 'recovery',
        error: error,
      );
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

  /// Our score for the day; null while no score stands.
  int? get score => day.value?.readiness;

  /// The served note for the page without the strap block, or null.
  String? get noteRecovery => dayNotes.value?.text(recoverySlot);

  /// The served note for the page with the strap block, or null.
  String? get noteStrapRead => dayNotes.value?.text(strapReadSlot);

  /// The contributor rows the frame draws, in a fixed order. The four rows
  /// OpenPencil draws stay in place with no value when their input is missing;
  /// HRV balance and skin temperature are listed only when the server sends a
  /// value for them.
  List<ContributorRead> get contributors {
    if (state != RecoveryState.scored) return const [];
    final components =
        day.value?.readinessComponents?.contributors ??
        const <ReadinessContributor>[];
    final rows = <ContributorRead>[];
    for (final name in _contributorNames) {
      final component = _component(name, components);
      if (_servedOnlyNames.contains(name) && component?.value == null) continue;
      rows.add(
        ContributorRead(
          name: name,
          value: _contributorValue(name, component?.value),
          delta: _contributorDelta(name, component),
          tone: _rowTone(name, component),
        ),
      );
    }
    return rows;
  }

  /// The contributors whose change holds the day back, in OpenPencil order.
  List<String> get heldBackContributors {
    if (state != RecoveryState.scored) return const [];
    final components =
        day.value?.readinessComponents?.contributors ??
        const <ReadinessContributor>[];
    return [
      for (final name in _flagNames)
        if (_tone(name, _component(name, components)?.delta) ==
            ContributorTone.holdsBack)
          name,
    ];
  }

  /// The raw signals shown instead of contributors while our score is
  /// withheld.
  List<RawSignalRead> get rawSignals {
    if (!_showsRawSignals) return const [];
    final current = day.value;
    return [
      RawSignalRead(name: 'hrv', value: _numberOrDash(current?.hrvRmssd)),
      RawSignalRead(
        name: 'sleeping_hr',
        value: _numberOrDash(current?.restingHr),
      ),
      RawSignalRead(name: 'resp_rate', value: _oneDecimal(current?.respRate)),
      RawSignalRead(name: 'sleep', value: _sleepSignal(current)),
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

  /// Nights counted towards the baseline while calibrating; null otherwise.
  int? get learningNights {
    if (state != RecoveryState.calibrating) return null;
    return day.value?.readinessComponents?.baselineNights;
  }

  /// The strap's own reading; null when the strap recorded nothing.
  StrapReadView? get strapRead {
    final strap = day.value?.strapReadiness;
    if (strap == null) return null;
    return StrapReadView(
      score: strap.score,
      scores: [
        StrapScoreRead(name: 'hrv', value: _count(strap.components?.hrv)),
        StrapScoreRead(
          name: 'skin_temp',
          value: _count(strap.components?.skinTemp),
        ),
        StrapScoreRead(
          name: 'resting_hr',
          value: _count(strap.components?.restingHr),
        ),
        StrapScoreRead(
          name: 'breathing',
          value: _count(strap.components?.breathing),
        ),
      ],
      sleepHrvMs: strap.sleepHrvMs,
      sleepRhrBpm: strap.sleepRhrBpm,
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

  /// The row's value text. HRV balance is served as the 7-day mean of
  /// ln(HRV ms) and shows in ms; skin temperature is an absolute reading.
  String? _contributorValue(String name, double? value) {
    if (value == null) return null;
    return _trim(name == 'hrv_balance' ? math.exp(value) : value);
  }

  /// The row's change text. HRV balance's served delta is in ln units, so it
  /// shows as the ms difference between today's mean and the baseline mean.
  String? _contributorDelta(String name, ReadinessContributor? component) {
    final delta = component?.delta;
    final value = component?.value;
    if (name != 'hrv_balance' || delta == null || value == null) {
      return _signedDelta(delta);
    }
    return _signedDelta(math.exp(value) - math.exp(value - delta));
  }

  /// The row's tone. HRV balance and skin temperature take the server's
  /// effect word, since skin temperature is two-sided and a delta direction
  /// cannot say whether it helped; without one they fall back to the delta
  /// rule, or to even for skin temperature. The other rows use the delta rule.
  ContributorTone _rowTone(String name, ReadinessContributor? component) {
    if (!_servedOnlyNames.contains(name)) return _tone(name, component?.delta);
    final effect = component?.effect;
    if (effect != null) {
      return switch (effect) {
        ContributorEffect.helping => ContributorTone.helps,
        ContributorEffect.normal => ContributorTone.even,
        ContributorEffect.holdingBackALittle ||
        ContributorEffect.holdingBack => ContributorTone.holdsBack,
      };
    }
    return name == 'skin_temp'
        ? ContributorTone.even
        : _tone(name, component?.delta);
  }

  String? _count(int? value) => value?.toString();

  String _numberOrDash(double? value) => value == null ? '—' : _trim(value);

  /// `15.0`, `14.8`: the raw breath rate always carries its decimal.
  String _oneDecimal(double? value) =>
      value == null ? '—' : value.toStringAsFixed(1);

  String _sleepSignal(DayMetric? day) {
    final minutes = day?.sleepMins;
    if (minutes != null) return _duration(minutes);
    return day?.sleepScore?.toString() ?? '—';
  }

  /// `7h 12m`, with the minutes always two digits.
  static String _duration(int minutes) {
    final hours = minutes ~/ 60;
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return '${hours}h ${rest}m';
  }

  /// `52`, `14.2`: one decimal at most, no trailing zero.
  static String _trim(double value) {
    var fixed = value.toStringAsFixed(1);
    if (fixed.contains('.')) {
      fixed = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return fixed;
  }

  /// Whether the delta helped, from its direction against the direction each
  /// contributor helps in. Owner decision 2026-12-10: higher HRV, sleep, HRV
  /// balance and load help; lower sleeping HR, breathing rate and skin
  /// temperature help.
  static ContributorTone _tone(String name, double? delta) {
    if (delta == null || delta.abs() < evenDeltaBand) {
      return ContributorTone.even;
    }
    final higherHelps = switch (name) {
      'sleeping_hr' || 'resp_rate' || 'skin_temp' => false,
      _ => true,
    };
    final helps = higherHelps ? delta > 0 : delta < 0;
    return helps ? ContributorTone.helps : ContributorTone.holdsBack;
  }

  /// `+6`, `−3`, `+0.1`; `0` for no change.
  static String? _signedDelta(double? delta) {
    if (delta == null) return null;
    if (delta == 0) return '0';
    final text = _trim(delta.abs());
    return delta > 0 ? '+$text' : '−$text';
  }
}
