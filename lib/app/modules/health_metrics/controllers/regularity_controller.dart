import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// The Regularity page states OpenPencil draws (`health-metrics/regularity`). OpenPencil
/// calls the scored state `index`; `Enum.index` owns that name, so here it is
/// [scored]. [rangeScored] and [rangeEmpty] are the M, 6M and Y tiles.
enum RegularityPageState {
  loading,
  failed,
  offline,
  notEnoughNights,
  scored,
  rangeScored,
  rangeEmpty,
}

/// The span the Regularity page shows, in the order of the period tiles. The
/// server serves no single-night index, so [day] is never selectable.
enum RegularityPeriod {
  day,
  week,
  month,
  sixMonths,
  year;

  /// 6M and Y read the yearly trend's weekly averages; W and M read the
  /// day's own nights and 30-night series.
  bool get fromTrend => this == sixMonths || this == year;

  /// The latest weekly averages 6M and Y keep.
  int get weeks => this == sixMonths ? 26 : 52;
}

/// The three words the 30-night strip dots share. Ticket 051's strip cutoffs
/// only: the hero carries no band until the server sends one.
enum RegularityBand {
  regular,
  fair,
  irregular;

  /// The lowest strip score in the regular band.
  static const int regularFloor = 70;

  /// The lowest strip score in the fair band.
  static const int fairFloor = 50;

  /// The strip band for a 0 to 100 nightly score: 70 and above is regular,
  /// 50 to 69 fair, below 50 irregular. A score the server does not send has
  /// no band.
  static RegularityBand? fromScore(int? score) {
    if (score == null) return null;
    if (score >= regularFloor) return regular;
    if (score >= fairFloor) return fair;
    return irregular;
  }
}

/// One row of the bed-and-wake chart: a night's place on the 21:00 to 09:00
/// axis, in minutes from the axis start.
class RegularityBar {
  const RegularityBar({
    required this.dayKey,
    required this.weekday,
    this.fromMinute,
    this.toMinute,
    required this.isLatest,
  });

  final String dayKey;

  /// The day's weekday as `DateTime.monday` to `DateTime.sunday`, or null
  /// when the day key cannot be read.
  final int? weekday;

  /// When the night's sleep starts, or null when the night has no onset.
  final int? fromMinute;

  /// When the night's sleep ends, or null when the night has no wake time.
  final int? toMinute;

  /// True for the newest night, which OpenPencil draws dark.
  final bool isLatest;

  bool get hasSleep => fromMinute != null && toMinute != null;
}

/// Health metrics › Regularity: the Sleep Regularity Index, the seven nights
/// the bed-and-wake chart draws and the 30-night score strip.
class RegularityController extends GetxController {
  RegularityController({
    required String dayKey,
    required HealthMetricsService healthMetrics,
    required MetricSeriesService series,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _health = healthMetrics,
       _series = series,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.regularity';

  /// The chart's first minute, 21:00.
  static const int axisStartMinute = 21 * 60;

  /// The chart's length, 21:00 to 09:00.
  static const int axisLengthMinutes = 12 * 60;

  /// The id the yearly trend route knows this metric by.
  static const String trendMetricId = 'regularity';

  /// The nights the M tile draws.
  static const int monthNights = 30;

  final HealthMetricsService _health;
  final MetricSeriesService _series;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<RegularityDay> regularity = Rxn<RegularityDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The selected period tile; the page opens on the week.
  final Rx<RegularityPeriod> period = RegularityPeriod.week.obs;

  /// The 6M and Y read: the yearly trend that ends on [dayKey], with its own
  /// state, since W and M never make it.
  final Rx<LoadStatus> trendStatus = LoadStatus.loading.obs;
  final Rxn<YearTrend> trend = Rxn<YearTrend>();

  /// Counts loads so a slow earlier reply cannot replace a newer one, on the
  /// same day as much as on a new day.
  int _generation = 0;

  /// The day [trend] was read for, so choosing 6M then Y reads it once.
  String? _trendDay;
  int _trendGeneration = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then a day with too few nights. The hero carries no
  /// band word: the server sends no hero band yet, so the page never judges
  /// the index itself.
  RegularityPageState get pageState {
    final selected = period.value;
    switch (selected.fromTrend ? trendStatus.value : status.value) {
      case LoadStatus.loading:
        return RegularityPageState.loading;
      case LoadStatus.failed:
        return RegularityPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (!selected.fromTrend && regularity.value == null) {
      return RegularityPageState.failed;
    }
    if (_connectivity.offline.value) return RegularityPageState.offline;
    if (selected == RegularityPeriod.month || selected.fromTrend) {
      return rangeWithData == 0
          ? RegularityPageState.rangeEmpty
          : RegularityPageState.rangeScored;
    }
    if (!hasEnoughNights) return RegularityPageState.notEnoughNights;
    return RegularityPageState.scored;
  }

  int? get index => regularity.value?.index;

  int get nightsUsed => regularity.value?.nightsUsed ?? 0;

  int get minNights => regularity.value?.minNights ?? 5;

  /// True when the day has at least [minNights] nights of wear; the index may
  /// still be null when no minutes are comparable. The one predicate both
  /// [pageState] and the tests read.
  bool get hasEnoughNights => nightsUsed >= minNights;

  String? get usualOnset => regularity.value?.usual?.onset;

  String? get usualWake => regularity.value?.usual?.wake;

  /// Where the usual onset and wake sit on the chart axis, in minutes from
  /// [axisStartMinute]; null when the server sends no time.
  int? get usualOnsetMinute => _axisMinute(usualOnset, beforeStart: true);

  int? get usualWakeMinute => _axisMinute(usualWake, beforeStart: false);

  List<RegularityNight> get nights =>
      regularity.value?.nights ?? const <RegularityNight>[];

  /// The seven rows of the bed-and-wake chart, oldest first. A row without a
  /// night keeps its weekday label and draws no bar.
  List<RegularityBar> get bars {
    final byDay = <String, RegularityNight>{
      for (final night in nights) night.dayKey: night,
    };
    final result = <RegularityBar>[];
    for (var offset = 6; offset >= 0; offset--) {
      final key = _shift(dayKey.value, -offset);
      if (key == null) return const [];
      result.add(_bar(key, byDay[key], latest: offset == 0));
    }
    return result;
  }

  /// The 30 cells of the score strip, oldest first. A night the server did
  /// not score stays empty.
  List<RegularityBand?> get dots => [
    for (final score in _monthScores) RegularityBand.fromScore(score),
  ];

  /// The score of each of the 30 nights ending on [dayKey], oldest first; null
  /// for a night the series does not score.
  List<int?> get _monthScores {
    final scores = <String, int?>{
      for (final night
          in regularity.value?.series30 ?? const <RegularityNightScore>[])
        night.dayKey: night.score,
    };
    final result = <int?>[];
    for (var offset = monthNights - 1; offset >= 0; offset--) {
      final key = _shift(dayKey.value, -offset);
      result.add(key == null ? null : scores[key]);
    }
    return result;
  }

  /// The weekly averages 6M or Y keeps, oldest first; none until the trend
  /// is read.
  List<YearTrendPoint> get _trendPoints {
    final points = trend.value?.points ?? const <YearTrendPoint>[];
    final weeks = period.value.weeks;
    return points.length <= weeks
        ? points
        : points.sublist(points.length - weeks);
  }

  /// One value per bar for M, 6M and Y, oldest first: a night's score or a
  /// week's average score. A night or week with none stays null, a gap.
  List<double?> get rangeValues => switch (period.value) {
    RegularityPeriod.month => [
      for (final score in _monthScores) score?.toDouble(),
    ],
    RegularityPeriod.sixMonths ||
    RegularityPeriod.year => [for (final point in _trendPoints) point.avg],
    _ => const [],
  };

  /// The bars that carry a value.
  int get rangeWithData => rangeValues.whereType<double>().length;

  /// The mean of the bars that carry a value, rounded; null with none.
  int? get rangeAverage {
    final values = rangeValues.whereType<double>().toList();
    if (values.isEmpty) return null;
    return (values.fold<double>(0, (sum, value) => sum + value) / values.length)
        .round();
  }

  /// The day keys the range's first and last bar reach: 30 nights back for
  /// M, the weekly buckets' first week and the trend's last day for 6M and
  /// Y. Null while there is no range.
  String? get rangeStart => switch (period.value) {
    RegularityPeriod.month => _shift(dayKey.value, 1 - monthNights),
    RegularityPeriod.sixMonths ||
    RegularityPeriod.year => _trendPoints.firstOrNull?.weekStart,
    _ => null,
  };

  String? get rangeEnd => switch (period.value) {
    RegularityPeriod.month => dayKey.value,
    RegularityPeriod.sixMonths || RegularityPeriod.year =>
      _trendPoints.isEmpty ? null : trend.value?.toDayKey,
    _ => null,
  };

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again, with the trend too while 6M
  /// or Y is selected.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    // The note belongs to the day it was read for; a failed read for the new
    // day must not leave the old day's note on screen.
    dayNotes.value = null;
    _trendDay = null;
    await Future.wait([load(), if (period.value.fromTrend) _loadTrend()]);
  }

  /// Selects a period tile. Day is not served and is ignored; 6M and Y read
  /// the yearly trend once, when first chosen for the day.
  Future<void> selectPeriod(RegularityPeriod next) async {
    if (next == RegularityPeriod.day || next == period.value) return;
    period.value = next;
    if (next.fromTrend) await _loadTrend();
  }

  /// Opens the Sleep trend on the Trends tab for the page's day.
  void openSleep() => _openTrend('sleep');

  /// Opens the Stress trend on the Trends tab for the page's day.
  void openStress() => _openTrend('stress');

  void _openTrend(String metric) => unawaited(
    Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: metric,
      dayKey: dayKey.value,
    ),
  );

  void retry() =>
      unawaited(period.value.fromTrend ? _loadTrend(force: true) : load());

  /// Reads the yearly trend that ends on the page's day. Today reads the
  /// current year; an earlier day names its end. A reply for an earlier
  /// choice never replaces a newer one.
  Future<void> _loadTrend({bool force = false}) async {
    final anchor = dayKey.value;
    if (!force &&
        _trendDay == anchor &&
        trendStatus.value == LoadStatus.ready) {
      return;
    }
    final generation = ++_trendGeneration;
    trendStatus.value = LoadStatus.loading;
    try {
      final read = anchor == todayDayKey()
          ? await _series.fetchYearTrend(trendMetricId)
          : await _series.fetchYearTrend(trendMetricId, to: anchor);
      if (generation != _trendGeneration) return;
      trend.value = read;
      _trendDay = anchor;
      trendStatus.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _trendGeneration) return;
      _trendDay = null;
      trendStatus.value = LoadStatus.failed;
    }
  }

  /// Reads the day's index, its nights and the hand note in parallel. A note
  /// failure keeps the same day's note ([setDay] clears it on a day change).
  /// Every reply checks the load's
  /// generation before it commits, so a slower earlier load, same day
  /// included, never replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(generation, key);
    try {
      final day = await _health.fetchRegularity(key);
      if (generation != _generation) return;
      regularity.value = day;
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    if (generation != _generation) return;
    await notes;
  }

  RegularityBar _bar(
    String key,
    RegularityNight? night, {
    required bool latest,
  }) {
    DateTime? date;
    try {
      date = dayKeyToDate(key);
    } on FormatException {
      date = null;
    }
    final from = _axisMinute(night?.onset, beforeStart: true);
    final rawTo = _axisMinute(night?.wake, beforeStart: false);
    final to = from == null || rawTo == null
        ? null
        : (rawTo < from ? from : rawTo);
    return RegularityBar(
      dayKey: key,
      weekday: date?.weekday,
      fromMinute: from,
      toMinute: to,
      isLatest: latest,
    );
  }

  /// Where a clock time sits on the chart axis, clamped to its ends when the
  /// time falls outside the 19:30 to 09:30 window.
  int? _axisMinute(String? clock, {required bool beforeStart}) {
    final minute = _clockMinutes(clock);
    if (minute == null) return null;
    final offset = (minute - axisStartMinute + 1440) % 1440;
    if (offset > axisLengthMinutes) {
      return beforeStart ? 0 : axisLengthMinutes;
    }
    return offset;
  }

  String? _shift(String key, int days) {
    try {
      return shiftDayKey(key, days);
    } on FormatException {
      return null;
    }
  }

  int? _clockMinutes(String? clock) {
    if (clock == null) return null;
    final parts = clock.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  Future<void> _readNotes(int generation, String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation != _generation) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Regularity notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
