import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';

/// The Steps page states Pen draws (`health-metrics/steps`).
enum StepsPageState {
  loading,
  failed,
  offline,
  noSteps,
  behindUsual,
  hourlyBars,
  goalMet,
}

/// The words of the steps chip beside the number.
enum StepsChip { goalMet, ahead, behindUsual }

/// How one hour of the bar strip is drawn.
enum StepsBarTone { past, peak, current, future }

/// One hour of the bar strip: its height in the Pen's 86 px chart and the
/// weight it carries.
class StepsBar {
  const StepsBar({
    required this.hour,
    required this.height,
    required this.tone,
  });

  final int hour;
  final double height;
  final StepsBarTone tone;
}

/// Health metrics › Steps: the day's steps by hour against the goal and the
/// usual count by now, plus the last 30 days.
///
/// The day total comes from the daily metrics history; the hourly split, the
/// goal, the goal time and the usual count come from `GET /api/steps`.
class StepsController extends GetxController {
  StepsController({
    required String dayKey,
    required DailyMetricsService metrics,
    required StepsService steps,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _metrics = metrics,
       _steps = steps,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.steps';

  /// The tallest bar on the strip, in the Pen's pixels.
  static const double chartHeight = 86;

  /// Steps in an hour that fill the strip. A taller hour grows the scale.
  static const double barFullScale = 6000;

  /// The stub the strip draws for a recorded hour with no steps.
  static const double zeroBarHeight = 4;

  /// The faint track the strip draws for an hour that has not happened yet.
  static const double futureBarHeight = 3;

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');
  static final DateFormat _clock = DateFormat('HH:mm');

  final DailyMetricsService _metrics;
  final StepsService _steps;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<StepsDay> steps = Rxn<StepsDay>();
  final Rxn<DayMetric> metric = Rxn<DayMetric>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state Pen names, in a fixed priority order: the request first,
  /// then a day with no steps, then the saved copy, then the chip's three
  /// outcomes.
  StepsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return StepsPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return StepsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (steps.value == null) return StepsPageState.failed;
    final total = this.total;
    if (total == null || total == 0) return StepsPageState.noSteps;
    if (_connectivity.offline.value) return StepsPageState.offline;
    return switch (chip) {
      StepsChip.goalMet => StepsPageState.goalMet,
      StepsChip.ahead => StepsPageState.hourlyBars,
      StepsChip.behindUsual => StepsPageState.behindUsual,
    };
  }

  /// The day total, from the history's daily metrics.
  int? get total => metric.value?.steps;

  int? get goal => steps.value?.goal;

  DateTime? get goalMetAt => steps.value?.goalMetAt;

  int? get usualByNow => steps.value?.usualByNow;

  DateTime? get asOfAt => steps.value?.asOfAt;

  List<int> get hourly => steps.value?.hourly ?? const [];

  List<StepsDayTotal> get totals30 => steps.value?.totals30 ?? const [];

  /// The chip rule: the goal first, then the usual count by now. A total at
  /// the usual count is ahead; a total at the goal has met it.
  StepsChip get chip {
    final total = this.total ?? 0;
    final goal = this.goal;
    if (goal != null && total >= goal) return StepsChip.goalMet;
    final usual = usualByNow;
    if (usual == null || total >= usual) return StepsChip.ahead;
    return StepsChip.behindUsual;
  }

  double get fillFraction {
    final goal = this.goal;
    final total = this.total;
    if (goal == null || goal <= 0 || total == null) return 0;
    return (total / goal).clamp(0, 1).toDouble();
  }

  /// Where the usual count by now sits on the goal bar; null with no goal.
  double? get usualFraction {
    final goal = this.goal;
    final usual = usualByNow;
    if (goal == null || goal <= 0 || usual == null) return null;
    return (usual / goal).clamp(0, 1).toDouble();
  }

  /// `75`, the rounded share of the goal reached.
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
    return instant == null ? null : _clock.format(istWallClock(instant));
  }

  /// `18:32`, the goal time in IST.
  String? get goalMetClock {
    final instant = goalMetAt;
    return instant == null ? null : _clock.format(istWallClock(instant));
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  /// `MON 30 NOV`, the selected day as Pen writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  /// The 24 hours of the bar strip. Hours past the last recorded one are a
  /// faint track, the hour being recorded is accent, and a recorded hour with
  /// no steps keeps a small stub. The tallest hour is dark while the day is
  /// not behind usual, and so is the hour the goal was met in.
  List<StepsBar> get bars {
    final values = hourly;
    final current = currentHour;
    final last = current ?? (values.isEmpty ? -1 : 23);
    var peakHour = -1;
    var peakSteps = 0;
    for (var hour = 0; hour <= last && hour < values.length; hour++) {
      final value = values[hour];
      if (value > peakSteps) {
        peakSteps = value;
        peakHour = hour;
      }
    }
    final scale = math.max(barFullScale, peakSteps);
    final goalHour = goalMetAt == null ? null : istWallClock(goalMetAt!).hour;
    final markPeak = chip != StepsChip.behindUsual;
    return [
      for (var hour = 0; hour < 24; hour++)
        if (hour >= values.length || hour > last)
          StepsBar(
            hour: hour,
            height: futureBarHeight,
            tone: StepsBarTone.future,
          )
        else if (values[hour] == 0)
          StepsBar(
            hour: hour,
            height: zeroBarHeight,
            tone: hour == last ? StepsBarTone.current : StepsBarTone.past,
          )
        else
          StepsBar(
            hour: hour,
            height: math.min(
              chartHeight,
              math.max(
                zeroBarHeight,
                values[hour] / scale * chartHeight,
              ),
            ),
            tone: hour == last
                ? StepsBarTone.current
                : (markPeak && hour == peakHour) || hour == goalHour
                ? StepsBarTone.peak
                : StepsBarTone.past,
          ),
    ];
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

  /// Reads the day's total, its hourly split and the hand note in parallel.
  /// A note failure leaves the note null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    try {
      // Both reads are listened to at once, so a failed one is caught here
      // rather than reaching the zone as an unhandled error.
      final results = await Future.wait<Object?>([
        _metrics.fetchDay(key),
        _steps.fetchDay(key),
      ]);
      if (key != dayKey.value) return;
      metric.value = results[0] as DayMetric?;
      steps.value = results[1] as StepsDay;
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
        'Steps notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
