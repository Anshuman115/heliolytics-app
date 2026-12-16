import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

/// The Night vitals page states OpenPencil draws (`health-metrics/night-vitals`).
enum NightVitalsPageState { lines, noNightHr, loading, failed, offline }

/// Health metrics › Night vitals: the lowest and average asleep heart rate,
/// the heart rate and breathing lines over the night, and the night's HRV.
class NightVitalsController extends GetxController {
  NightVitalsController({
    required String dayKey,
    required SleepService sleep,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _sleep = sleep,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.night-vitals';

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');
  static final DateFormat _clock = DateFormat('HH:mm');

  final SleepService _sleep;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<NightVitals> night = Rxn<NightVitals>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// Drops every write from a load that a newer load replaced.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then a night without a heart rate line.
  NightVitalsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return NightVitalsPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return NightVitalsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (night.value == null) return NightVitalsPageState.failed;
    if (_connectivity.offline.value) return NightVitalsPageState.offline;
    if (!hasNightHr) return NightVitalsPageState.noNightHr;
    return NightVitalsPageState.lines;
  }

  int? get hrMin => night.value?.hrMin;

  int? get hrAvgAsleep => night.value?.hrAvgAsleep;

  double? get hrv => night.value?.hrv;

  DateTime? get sleepStart => night.value?.sleepStart;

  DateTime? get sleepEnd => night.value?.sleepEnd;

  DateTime? get hrMinAt => night.value?.hrMinAt;

  List<NightVitalsPoint> get hrSeries =>
      night.value?.hrSeries ?? const <NightVitalsPoint>[];

  List<NightVitalsPoint> get breathSeries =>
      night.value?.breathSeries ?? const <NightVitalsPoint>[];

  /// True when the night has a heart rate line to draw.
  bool get hasNightHr => hrSeries.isNotEmpty;

  /// The Breath figure under the chart: the mean of the breathing series, or
  /// null when the night has no points.
  double? get breathMean {
    final points = breathSeries;
    if (points.isEmpty) return null;
    var total = 0.0;
    for (final point in points) {
      total += point.value;
    }
    return total / points.length;
  }

  /// `22:58`, the sleep window's start in IST.
  String? get sleepStartClock => _clockOf(sleepStart);

  /// `06:44`, the sleep window's end in IST.
  String? get sleepEndClock => _clockOf(sleepEnd);

  /// `03:40`, when the lowest heart rate happened, in IST.
  String? get hrMinClock => _clockOf(hrMinAt);

  /// True when the phone reports no network; the failed notice reads it to
  /// pick its line.
  bool get phoneOffline => _connectivity.offline.value;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  /// `Mon 30 Nov`, the selected day as the caption writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value));
    } on FormatException {
      return dayKey.value;
    }
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    await load();
  }

  void retry() => unawaited(load());

  /// Reads the night and the hand note in parallel. A note failure leaves the
  /// note null and the page loaded.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    // The note describes one day; a note for another day is never shown
    // beside this one's night.
    if (dayNotes.value?.dayKey != key) dayNotes.value = null;
    final notes = _readNotes(key, generation);
    try {
      final vitals = await _sleep.fetchNightVitals(key);
      if (!_isCurrent(generation, key)) return;
      night.value = vitals;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (!_isCurrent(generation, key)) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (!_isCurrent(generation, key)) return;
      status.value = LoadStatus.failed;
    }
    if (!_isCurrent(generation, key)) return;
    await notes;
  }

  String? _clockOf(DateTime? instant) =>
      instant == null ? null : _clock.format(istWallClock(instant));

  bool _isCurrent(int generation, String key) =>
      generation == _generation && key == dayKey.value;

  Future<void> _readNotes(String key, int generation) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (_isCurrent(generation, key)) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Night vitals notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
