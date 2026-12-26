import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';

/// The Steps page states OpenPencil draws (`health-metrics/steps`), plus
/// [range] for the W, M, 6M and Y tiles.
enum StepsPageState {
  loading,
  failed,
  offline,
  noSteps,
  behindUsual,
  hourlyBars,
  goalMet,
  range,
}

/// The span the Steps page shows, in the order of the period tiles.
enum StepsPeriod {
  day(1),
  week(7),
  month(30),
  sixMonths(26 * 7),
  year(52 * 7);

  const StepsPeriod(this.days);

  /// The days the span reaches back over, the page's day included. The year
  /// stays inside the daily metrics' 366 day cap.
  final int days;

  /// 6M and Y read the dated daily metrics history, drawn as weekly averages;
  /// W and M read the page's own 30 day totals.
  bool get fromHistory => this == sixMonths || this == year;
}

/// The words of the steps chip beside the number; [none] when there is no
/// usual count to compare with.
enum StepsChip { goalMet, ahead, behindUsual, none }

/// How one hour of the bar strip is drawn.
enum StepsBarTone { past, peak, current, future }

/// One hour of the bar strip: its height in the OpenPencil's 86 px chart and the
/// weight it carries.
class StepsBar {
  const StepsBar({
    required this.height,
    required this.tone,
  });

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
    DateTime Function() now = DateTime.now,
  }) : dayKey = dayKey.obs,
       _now = now,
       _metrics = metrics,
       _steps = steps,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.steps';

  /// The tallest bar on the strip, in the OpenPencil's pixels.
  static const double chartHeight = 86;

  /// The stub the strip draws for a recorded hour with no steps.
  static const double zeroBarHeight = 4;

  /// The faint track the strip draws for an hour that has not happened yet.
  static const double futureBarHeight = 3;

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  final DailyMetricsService _metrics;
  final StepsService _steps;
  final NotesService _notes;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<StepsDay> steps = Rxn<StepsDay>();
  final Rxn<DayMetric> metric = Rxn<DayMetric>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The selected period tile; [selectPeriod] moves it.
  final Rx<StepsPeriod> period = StepsPeriod.day.obs;

  /// The state of the 6M and Y history read, which W and M never make.
  final Rx<LoadStatus> historyStatus = LoadStatus.loading.obs;
  final RxList<DayMetric> history = <DayMetric>[].obs;

  /// The period and day [history] was read for, so a repeated tap does not
  /// read it again.
  String? _historyKey;
  int _historyGeneration = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then a day with no steps, then the saved copy, then the chip's three
  /// outcomes.
  StepsPageState get pageState {
    final selected = period.value;
    switch (selected.fromHistory ? historyStatus.value : status.value) {
      case LoadStatus.loading:
        return StepsPageState.loading;
      case LoadStatus.failed:
        return StepsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (selected != StepsPeriod.day) {
      if (!selected.fromHistory && steps.value == null) {
        return StepsPageState.failed;
      }
      if (rangeDaysWithData == 0) return StepsPageState.noSteps;
      if (_connectivity.offline.value) return StepsPageState.offline;
      return StepsPageState.range;
    }
    if (steps.value == null) return StepsPageState.failed;
    final total = this.total;
    if (total == null || total == 0) return StepsPageState.noSteps;
    if (_connectivity.offline.value) return StepsPageState.offline;
    return switch (chip) {
      StepsChip.goalMet => StepsPageState.goalMet,
      StepsChip.ahead || StepsChip.none => StepsPageState.hourlyBars,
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
  /// the usual count is ahead; a total at the goal has met it; a day without
  /// a usual count is neither ahead nor behind.
  StepsChip get chip {
    final total = this.total ?? 0;
    final goal = this.goal;
    if (goal != null && total >= goal) return StepsChip.goalMet;
    final usual = usualByNow;
    if (usual == null) return StepsChip.none;
    return total >= usual ? StepsChip.ahead : StepsChip.behindUsual;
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
    return displayGoalPercent(total, goal);
  }

  /// The steps still to go once the share would round up to the goal, so a day
  /// just short of it never reads as done; null otherwise.
  int? get lastStepsToGoal {
    final goal = this.goal;
    final total = this.total;
    if (goal == null || goal <= 0 || total == null || total >= goal) {
      return null;
    }
    return (total * 100 / goal).round() < 100 ? null : goal - total;
  }

  /// The steps counted past the goal; null at or under it.
  int? get stepsAboveGoal {
    final goal = this.goal;
    final total = this.total;
    if (goal == null || goal <= 0 || total == null || total <= goal) {
      return null;
    }
    return total - goal;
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

  /// `18:32`, the goal time in IST.
  String? get goalMetClock {
    final instant = goalMetAt;
    return instant == null ? null : formatWallClock(istWallClock(instant));
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  /// True while a later day exists to move to; the next chevron stops at today.
  bool get canGoNext => dayKey.value.compareTo(todayDayKey(now: _now())) < 0;

  /// The first day of the range the period shows, the page's day last.
  String get rangeStart => shiftDayKey(dayKey.value, 1 - period.value.days);

  /// The steps of every day the range has a count for. A day the server did
  /// not send, and a day it sent with no steps, is missing, never a zero.
  Map<String, int> get _rangeCounts {
    final counts = <String, int>{};
    final days = period.value.fromHistory
        ? [
            for (final day in history)
              if (day.steps != null) (dayKey: day.dayKey, steps: day.steps!),
          ]
        : [
            for (final total in totals30)
              (dayKey: total.dayKey, steps: total.steps),
          ];
    final first = rangeStart;
    final last = dayKey.value;
    for (final day in days) {
      if (day.steps > 0 &&
          day.dayKey.compareTo(first) >= 0 &&
          day.dayKey.compareTo(last) <= 0) {
        counts[day.dayKey] = day.steps;
      }
    }
    return counts;
  }

  /// The days of the range that have a count.
  int get rangeDaysWithData => _rangeCounts.length;

  /// The mean steps of the days that have a count; null with none.
  int? get rangeAverage {
    final counts = _rangeCounts.values;
    if (counts.isEmpty) return null;
    return (counts.fold<int>(0, (sum, steps) => sum + steps) / counts.length)
        .round();
  }

  /// One bar per day for W and M, one per week for 6M and Y, oldest first.
  /// A bar is the mean steps of its days that have a count, or null for a
  /// span with none.
  List<double?> get rangeBars {
    final counts = _rangeCounts;
    final selected = period.value;
    final start = rangeStart;
    if (!selected.fromHistory) {
      return [
        for (var day = 0; day < selected.days; day++)
          counts[shiftDayKey(start, day)]?.toDouble(),
      ];
    }
    return [
      for (var week = 0; week < selected.days ~/ 7; week++)
        _mean([
          for (var day = 0; day < 7; day++)
            counts[shiftDayKey(start, week * 7 + day)],
        ]),
    ];
  }

  double? _mean(List<int?> values) {
    final present = values.whereType<int>().toList();
    if (present.isEmpty) return null;
    return present.fold<int>(0, (sum, value) => sum + value) / present.length;
  }

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  /// The 24 hours of the bar strip, scaled so the day's busiest hour fills the
  /// strip. Hours past the last recorded one are a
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
    final goalHour = goalMetAt == null ? null : istWallClock(goalMetAt!).hour;
    final markPeak = chip != StepsChip.behindUsual;
    return [
      for (var hour = 0; hour < 24; hour++)
        if (hour >= values.length || hour > last)
          const StepsBar(height: futureBarHeight, tone: StepsBarTone.future)
        else if (values[hour] == 0)
          StepsBar(
            height: zeroBarHeight,
            tone: hour == last ? StepsBarTone.current : StepsBarTone.past,
          )
        else
          StepsBar(
            height: math.min(
              chartHeight,
              math.max(zeroBarHeight, values[hour] / peakSteps * chartHeight),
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
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey(now: _now());
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again, with the history too while
  /// 6M or Y is selected.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    dayNotes.value = null;
    _historyKey = null;
    await Future.wait([load(), if (period.value.fromHistory) _loadHistory()]);
  }

  Future<void> previousDay() => setDay(shiftDayKey(dayKey.value, -1));

  /// The next day; never past today.
  Future<void> nextDay() =>
      canGoNext ? setDay(shiftDayKey(dayKey.value, 1)) : Future<void>.value();

  /// Selects a period tile. W and M draw from the loaded 30 day totals; 6M
  /// and Y read their history once, when first chosen for the day.
  Future<void> selectPeriod(StepsPeriod next) async {
    if (next == period.value) return;
    period.value = next;
    if (next.fromHistory) await _loadHistory();
  }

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
    } catch (_) {
      if (key != dayKey.value) return;
      status.value = LoadStatus.failed;
    }
    if (key != dayKey.value) return;
    await notes;
  }

  void retry() =>
      unawaited(period.value.fromHistory ? _loadHistory(force: true) : load());

  /// Reads the dated daily metrics of the selected 6M or Y span in one
  /// request. A reply for an earlier choice never replaces a newer one.
  Future<void> _loadHistory({bool force = false}) async {
    final selected = period.value;
    final anchor = dayKey.value;
    final key = '${selected.name}:$anchor';
    if (!force &&
        _historyKey == key &&
        historyStatus.value == LoadStatus.ready) {
      return;
    }
    final generation = ++_historyGeneration;
    historyStatus.value = LoadStatus.loading;
    try {
      final days = await _metrics.fetchRange(
        from: shiftDayKey(anchor, 1 - selected.days),
        to: anchor,
      );
      if (generation != _historyGeneration) return;
      history.assignAll(days);
      _historyKey = key;
      historyStatus.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _historyGeneration) return;
      _historyKey = null;
      historyStatus.value = LoadStatus.failed;
    }
  }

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
