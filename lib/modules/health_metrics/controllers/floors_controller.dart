import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/floors_day.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/health_metrics/controllers/metric_span.dart';

/// The Floors page states OpenPencil draws (`health-metrics/floors`).
enum FloorsPageState { loading, failed, neverCounted, flatDay, loaded }

/// The words of the chip beside the number.
enum FloorsChip { ahead, none }

/// How the 30 day strip classes one day.
enum FloorsDayBand { met, close, low, none }

/// How one hour of the bar strip is drawn.
enum FloorsBarTone { past, peak, current }

/// One hour of the bar strip: its height in the OpenPencil's 86 px chart and the
/// weight it carries.
class FloorsBar {
  const FloorsBar({
    required this.hour,
    required this.height,
    required this.tone,
  });

  final int hour;
  final double height;
  final FloorsBarTone tone;
}

/// One slot of the 30 day strip. A slot with no record has no day key and no
/// band.
class FloorsDayDot {
  const FloorsDayDot({
    this.dayKey,
    this.band = FloorsDayBand.none,
    this.isToday = false,
  });

  final String? dayKey;
  final FloorsDayBand band;
  final bool isToday;
}

/// Health metrics › Floors: the day's floors by hour against the goal, the
/// last recorded minute and the last 30 days.
///
/// Every value comes from `GET /api/floors`.
class FloorsController extends GetxController {
  FloorsController({
    required String dayKey,
    required HealthMetricsService health,
    required NotesService notes,
  }) : dayKey = dayKey.obs,
       _health = health,
       _notes = notes;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.floors';

  /// The tallest bar on the strip, in the OpenPencil's pixels.
  static const double chartHeight = 86;

  /// Floors in an hour that fill the strip. A taller hour grows the scale.
  static const double barFullScale = 3;

  /// The stub the strip draws for a recorded hour with no floors.
  static const double zeroBarHeight = 4;

  /// The days the strip draws, in three rows of ten.
  static const int stripDays = 30;

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  final HealthMetricsService _health;
  final NotesService _notes;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<FloorsDay> floors = Rxn<FloorsDay>();

  /// The range above the page.
  final Rx<MetricSpan> span = MetricSpan.day.obs;
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then a day with no recorded minute, then a recorded day with no floors,
  /// then the loaded day.
  FloorsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return FloorsPageState.loading;
      case LoadStatus.failed:
        return FloorsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    final day = floors.value;
    if (day == null) return FloorsPageState.failed;
    if (day.total == null || day.asOfAt == null) {
      return FloorsPageState.neverCounted;
    }
    if (day.total == 0) return FloorsPageState.flatDay;
    return FloorsPageState.loaded;
  }

  int? get total => floors.value?.total;

  int? get goal => floors.value?.goal;

  DateTime? get goalMetAt => floors.value?.goalMetAt;

  DateTime? get asOfAt => floors.value?.asOfAt;

  List<FloorsHour> get hourly => floors.value?.hourly ?? const [];

  List<FloorsDayTotal> get totals30 => floors.value?.totals30 ?? const [];

  /// True once the day's total reached the goal.
  bool get goalMet => goalMetAt != null;

  /// The chip rule: `Ahead` names a day whose goal has been met, and the chip
  /// is absent otherwise.
  FloorsChip get chip => goalMet ? FloorsChip.ahead : FloorsChip.none;

  double get fillFraction {
    final goal = this.goal;
    final total = this.total;
    if (goal == null || goal <= 0 || total == null) return 0;
    return (total / goal).clamp(0, 1).toDouble();
  }

  /// `80`, the rounded share of the goal reached.
  int? get percentOfGoal {
    final goal = this.goal;
    final total = this.total;
    if (goal == null || goal <= 0 || total == null) return null;
    return (total * 100 / goal).round();
  }

  /// The IST hour the day's records run to, or null without one.
  int? get currentHour {
    final instant = asOfAt;
    return instant == null ? null : istWallClock(instant).hour;
  }

  /// `15:10`, the last recorded minute in IST.
  String? get asOfClock {
    final instant = asOfAt;
    return instant == null ? null : formatWallClock(istWallClock(instant));
  }

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  /// The 24 hours of the bar strip. The tallest recorded hour fills the chart
  /// and the hour being recorded is accent; an hour with no floors keeps a
  /// small stub.
  List<FloorsBar> get bars {
    final values = <int, int>{for (final row in hourly) row.hour: row.floors};
    final current = currentHour;
    var peakHour = -1;
    var peakFloors = 0;
    for (var hour = 0; hour < 24; hour++) {
      final value = values[hour] ?? 0;
      if (value > peakFloors) {
        peakFloors = value;
        peakHour = hour;
      }
    }
    final scale = math.max(barFullScale, peakFloors).toDouble();
    return [
      for (var hour = 0; hour < 24; hour++)
        FloorsBar(
          hour: hour,
          height: math.min(
            chartHeight,
            math.max(zeroBarHeight, (values[hour] ?? 0) / scale * chartHeight),
          ),
          tone: hour == current
              ? FloorsBarTone.current
              : hour == peakHour && peakFloors > 0
              ? FloorsBarTone.peak
              : FloorsBarTone.past,
        ),
    ];
  }

  /// The 30 day strip, oldest first, padded with empty slots on the left so
  /// the newest day sits in the last slot.
  List<FloorsDayDot> get dots {
    final totals = totals30;
    final recent = totals.length > stripDays
        ? totals.sublist(totals.length - stripDays)
        : totals;
    final selected = dayKey.value;
    return [
      for (var index = recent.length; index < stripDays; index++)
        const FloorsDayDot(),
      for (final day in recent)
        FloorsDayDot(
          dayKey: day.dayKey,
          band: bandOf(day.classification),
          isToday: day.dayKey == selected,
        ),
    ];
  }

  /// The strip class for a server classification word.
  static FloorsDayBand bandOf(String? classification) =>
      switch (classification) {
        'met' => FloorsDayBand.met,
        'close' => FloorsDayBand.close,
        'low' => FloorsDayBand.low,
        _ => FloorsDayBand.none,
      };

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

  /// True while a later day exists; the next arrow stops at today.
  bool get canGoNext => dayKey.value.compareTo(todayDayKey()) < 0;

  Future<void> nextDay() =>
      canGoNext ? setDay(shiftDayKey(dayKey.value, 1)) : Future<void>.value();

  /// Reads the day's floors and the hand note in parallel. A note failure
  /// leaves the note null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    try {
      final day = await _health.fetchFloors(key);
      if (key != dayKey.value) return;
      floors.value = day;
      status.value = LoadStatus.ready;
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
        'Floors notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
