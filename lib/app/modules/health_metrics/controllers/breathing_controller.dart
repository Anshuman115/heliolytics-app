import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';

/// The Breathing disturbances page states OpenPencil draws
/// (`health-metrics/breathing-disturbances`).
enum BreathingPageState {
  loading,
  failed,
  offline,
  infoSheet,
  noData,
  aboveBand,
  inBand,
}

/// One night of the last-seven-nights chart: its value and where it sits
/// against the personal band.
class BreathingNightBar {
  const BreathingNightBar({
    required this.dayKey,
    required this.weekday,
    this.perHour,
    this.zone,
    required this.isLatest,
  });

  final String dayKey;

  /// The day's weekday as `DateTime.monday` to `DateTime.sunday`, or null
  /// when the day key cannot be read.
  final int? weekday;

  /// The night's events per hour, or null when the night has no value.
  final double? perHour;

  /// Where [perHour] sits against the band, or null without a value or band.
  final NormalZone? zone;

  /// True for last night, which OpenPencil draws in the accent.
  final bool isLatest;

  bool get hasValue => perHour != null;
}

/// Health metrics › Breathing disturbances: last night's events per hour
/// against the personal band and the seven nights behind it.
class BreathingController extends GetxController {
  BreathingController({
    required String dayKey,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _health = healthMetrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.breathing-disturbances';

  /// The top of the band scale OpenPencil draws, in events per hour. The band marker
  /// and the seven night dots share it.
  static const double axisMax = 10;

  static final DateFormat _clock = DateFormat('HH:mm');

  final HealthMetricsService _health;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows, the morning last night ended; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<BreathingDay> breathing = Rxn<BreathingDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the info sheet is over the page.
  final RxBool infoOpen = false.obs;

  /// Bumped by every [load]; a read that finishes after a newer one started
  /// writes nothing, so a slow older day never replaces the newer day.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then the sheet, then the night's value against the
  /// band.
  ///
  /// A value below the band has no frame of its own. It draws the in-band
  /// layout with no note, and [zone] tells the view where the marker sits.
  BreathingPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return BreathingPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return BreathingPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (breathing.value == null) return BreathingPageState.failed;
    if (_connectivity.offline.value) return BreathingPageState.offline;
    if (infoOpen.value) return BreathingPageState.infoSheet;
    if (perHour == null) return BreathingPageState.noData;
    if (zone == NormalZone.high) return BreathingPageState.aboveBand;
    return BreathingPageState.inBand;
  }

  /// Last night's event count, for the `33 events` line.
  int? get events => breathing.value?.events;

  /// Last night's events per hour, the hero number.
  double? get perHour => breathing.value?.perHour;

  double? get bandLow => breathing.value?.band?.low;

  double? get bandHigh => breathing.value?.band?.high;

  /// Where last night sits against the personal band. OpenPencil's chip and the
  /// marker share this one comparison.
  NormalZone? get zone => zoneOf(perHour, bandLow, bandHigh);

  /// The seven nights the chart draws, oldest first. The latest night comes
  /// from the hero value; the six before it come from the served series. A
  /// night without a value keeps its day and draws no dot.
  List<BreathingNightBar> get bars {
    final byDay = <String, BreathingNight>{
      for (final night in breathing.value?.nights7 ?? const <BreathingNight>[])
        night.dayKey: night,
    };
    final result = <BreathingNightBar>[];
    for (var offset = 6; offset >= 0; offset--) {
      final key = _shift(dayKey.value, -offset);
      if (key == null) return const [];
      final value = offset == 0 ? perHour : byDay[key]?.perHour;
      result.add(
        BreathingNightBar(
          dayKey: key,
          weekday: _weekday(key),
          perHour: value,
          zone: zoneOf(value, bandLow, bandHigh),
          isLatest: offset == 0,
        ),
      );
    }
    return result;
  }

  /// How many of the chart's seven nights sit above the band. OpenPencil has copy
  /// for exactly one night and for a run of two or more.
  int get nightsAboveBand =>
      bars.where((bar) => bar.zone == NormalZone.high).length;

  /// True when the phone reports no network; the failed notice reads it to
  /// pick its line.
  bool get phoneOffline => _connectivity.offline.value;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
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

  void openInfo() => infoOpen.value = true;

  void closeInfo() => infoOpen.value = false;

  /// Reads last night and the hand note in parallel. A note failure logs and
  /// leaves the note null; a failed night read keeps the last good reply and
  /// only changes the page state.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(generation, key);
    try {
      final day = await _health.fetchBreathing(key);
      if (generation != _generation) return;
      breathing.value = day;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    if (generation != _generation) return;
    await notes;
  }

  Future<void> _readNotes(int generation, String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation == _generation) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Breathing disturbances notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  String? _shift(String key, int days) {
    try {
      return shiftDayKey(key, days);
    } on FormatException {
      return null;
    }
  }

  int? _weekday(String key) {
    try {
      return dayKeyToDate(key).weekday;
    } on FormatException {
      return null;
    }
  }
}
