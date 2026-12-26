import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

/// The Recovery page state drawn in OpenPencil (`day-details/t3-recovery`).
enum RecoveryState {
  loading,
  scored,
  noScore,
  nothingStored,
  error,
}

/// One raw signal row shown when the strap has no score: the wire name and the
/// formatted value. The view supplies the label and the unit.
class RawSignalRead {
  const RawSignalRead({required this.name, required this.value});

  final String name;
  final String value;
}

/// State for the Recovery page of one day: the strap's score and the 30-day
/// baseline.
class RecoveryController extends GetxController {
  RecoveryController(
    this._metrics, {
    required NotesService notes,
    required SyncOrchestratorService sync,
    String? dayKey,
    DateTime Function() now = DateTime.now,
  }) : _notes = notes,
       _sync = sync,
       _now = now,
       dayKey = dayKey ?? todayDayKey(now: now());

  final DailyMetricsService _metrics;
  final NotesService _notes;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  /// The busy and failure state of "Sync now" and "Sync again".
  late final ManualSync manualSync = ManualSync(_sync);

  /// The day this page shows.
  final String dayKey;

  final status = LoadStatus.loading.obs;
  final day = Rxn<DayMetric>();

  /// The served handwritten note lines for [dayKey]. A failed fetch leaves
  /// them null and never fails the screen.
  final dayNotes = Rxn<DayNotes>();

  static const String noteSlot = 'day-details.t3-recovery';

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
    final metric = day.value;
    if (metric?.readiness != null) return RecoveryState.scored;
    return metric?.readinessComponents == null
        ? RecoveryState.nothingStored
        : RecoveryState.noScore;
  }

  /// The selected day as `Mon 30 Nov`.
  String get dayLabel => DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));

  /// The selected day beside its score: `Today`, `Yesterday` or its date.
  String get scoreDayLabel => formatDayLabel(dayKey, now: _now());

  /// The day's score; null while the strap has none.
  int? get score => day.value?.readiness;

  String? get note => dayNotes.value?.text(noteSlot);

  /// The raw signals shown when the strap has no score.
  List<RawSignalRead> get rawSignals {
    if (state != RecoveryState.noScore) return const [];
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

  int? get baselineAverage => day.value?.recoveryBaseline?.average;

  int? get baselineNightsScored => day.value?.recoveryBaseline?.nightsScored;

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
}
