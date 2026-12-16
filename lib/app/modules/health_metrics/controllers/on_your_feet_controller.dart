import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';

/// The On your feet states OpenPencil draws (`health-metrics/on-your-feet`), picked
/// from the loaded day in this order: loading, failed (the request itself),
/// no data (nothing classified), long sitting day, strap off, loaded.
enum OnYourFeetPageState {
  loading,
  failed,
  noData,
  longSittingDay,
  strapOff,
  loaded,
}

/// An off-wrist stretch as minutes from local midnight.
class OffWristGap {
  const OffWristGap({required this.startMinute, required this.endMinute});

  final int startMinute;
  final int endMinute;
}

/// Health metrics › On your feet: the day's standing, sitting, walking and
/// running minutes by hour, the longest sit and the stretches off the wrist.
///
/// Getters only; the view formats them and holds the copy.
class OnYourFeetController extends GetxController {
  OnYourFeetController({
    required String dayKey,
    required HealthMetricsService metrics,
    required NotesService notes,
  }) : dayKey = dayKey.obs,
       _metrics = metrics,
       _notes = notes;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.on-your-feet';

  /// Minutes in an hour. A full hour fills the chart's stack.
  static const int chartFullMinutes = 60;

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');
  static final DateFormat _clock = DateFormat('HH:mm');

  final HealthMetricsService _metrics;
  final NotesService _notes;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<OnYourFeetDay> day = Rxn<OnYourFeetDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first
  /// (loading, then failed), then a day with nothing classified, then the long
  /// sitting day, then the off-wrist day, then the ordinary loaded day.
  OnYourFeetPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return OnYourFeetPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return OnYourFeetPageState.failed;
      case LoadStatus.ready:
        break;
    }
    final data = day.value;
    if (data == null) return OnYourFeetPageState.noData;
    final totals = data.totals;
    if (totals == null || (data.coverage?.recordedMin ?? 0) <= 0) {
      return OnYourFeetPageState.noData;
    }
    if (totals.longSit) return OnYourFeetPageState.longSittingDay;
    if (data.offWrist.isNotEmpty) return OnYourFeetPageState.strapOff;
    return OnYourFeetPageState.loaded;
  }

  OnYourFeetTotals? get totals => day.value?.totals;

  /// Walk, stand and run minutes added together.
  int? get onFeetMin => totals?.onFeetMin;

  int? get walkMin => totals?.walkMin;

  int? get standMin => totals?.standMin;

  int? get runMin => totals?.runMin;

  int? get sitMin => totals?.sitMin;

  int? get longestSitMin => totals?.longestSitMin;

  bool get longSit => totals?.longSit ?? false;

  DateTime? get longestSitStartedAt => totals?.longestSitStartedAt;

  /// `14:00`, the longest sit's start in IST.
  String? get longestSitClock {
    final instant = longestSitStartedAt;
    return instant == null ? null : _clock.format(istWallClock(instant));
  }

  int get recordedMin => day.value?.coverage?.recordedMin ?? 0;

  int get offWristMin => day.value?.coverage?.offWristMin ?? 0;

  /// The day's 24 hours, hour 0 first. Hours the server did not send carry no
  /// minutes.
  List<OnYourFeetHour> get postureHours {
    final sent = day.value?.hourly ?? const <OnYourFeetHour>[];
    final byHour = <int, OnYourFeetHour>{
      for (final row in sent)
        if (row.hour >= 0 && row.hour < 24) row.hour: row,
    };
    return [
      for (var hour = 0; hour < 24; hour++)
        byHour[hour] ?? OnYourFeetHour(hour: hour),
    ];
  }

  /// The last hour with a classified minute, or null when none has one.
  int? get lastRecordedHour {
    final hours = postureHours;
    for (var hour = 23; hour >= 0; hour--) {
      final row = hours[hour];
      if (row.runMin + row.walkMin + row.standMin + row.sitMin > 0) {
        return hour;
      }
    }
    return null;
  }

  /// The off-wrist stretches as local minutes from midnight, in server order.
  List<OffWristGap> get offWristGaps => [
    for (final gap in day.value?.offWrist ?? const <OnYourFeetOffWrist>[])
      OffWristGap(
        startMinute: _minuteOfDay(gap.startedAt),
        endMinute: _minuteOfDay(gap.endedAt),
      ),
  ];

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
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

  Future<void> previousDay() => setDay(shiftDayKey(dayKey.value, -1));

  Future<void> nextDay() => setDay(shiftDayKey(dayKey.value, 1));

  /// Reads the day's posture data and the hand note in parallel. A note
  /// failure leaves the note null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    try {
      final data = await _metrics.fetchOnYourFeet(key);
      if (key != dayKey.value) return;
      day.value = data;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (key != dayKey.value) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (key != dayKey.value) return;
      status.value = LoadStatus.failed;
    }
    if (key != dayKey.value) return;
    await notes;
  }

  void retry() => unawaited(load());

  Future<void> _readNotes(String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (key == dayKey.value) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'On your feet notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}

int _minuteOfDay(DateTime instant) {
  final local = istWallClock(instant);
  return local.hour * 60 + local.minute;
}
