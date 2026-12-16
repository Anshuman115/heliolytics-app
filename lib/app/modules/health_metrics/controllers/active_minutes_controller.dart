import 'dart:async';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/metric_band.dart';

/// The Active minutes page states OpenPencil draws (`health-metrics/active-minutes`).
enum ActiveMinutesPageState {
  loading,
  failed,
  offline,
  weekVs150,
  aimMet,
  dayDetail,
}

/// The range selected above the page: the week total or one day's detail.
enum ActiveMinutesPeriod { day, week }

/// One bar of the seven day strip: the day's moderate and vigorous minutes.
class ActiveMinutesBar {
  const ActiveMinutesBar({
    required this.dayKey,
    required this.moderate,
    required this.vigorous,
    required this.weighted,
    required this.moderateShare,
    required this.vigorousShare,
    required this.fraction,
    required this.isSelectedDay,
  });

  final String dayKey;
  final int moderate;
  final int vigorous;

  /// Moderate plus twice the vigorous minutes, the height of the bar.
  final int weighted;

  /// The moderate part of this bar's height, from 0 to 1.
  final double moderateShare;

  /// The vigorous part of this bar's height, from 0 to 1.
  final double vigorousShare;

  /// The bar's height as a share of [ActiveMinutesController.barFullScale],
  /// from 0 to 1.
  final double fraction;

  /// True for the day the page shows, which OpenPencil draws in the accent.
  final bool isSelectedDay;
}

/// Health metrics › Active minutes: the rolling seven day weighted total
/// against the weekly aim, the seven day bars, one day's hours and the last
/// 30 days.
///
/// Getters only; the view formats them and holds the copy.
class ActiveMinutesController extends GetxController {
  ActiveMinutesController({
    required String dayKey,
    required HealthMetricsService metrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _metrics = metrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.active-minutes';

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');
  static final DateFormat _clock = DateFormat('HH:mm');
  static final DateFormat _letter = DateFormat('EEEEE');
  static final DateFormat _weekday = DateFormat('EEEE');

  final HealthMetricsService _metrics;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<ActiveMinutesDay> activeMinutes = Rxn<ActiveMinutesDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The range above the page, the week by default as OpenPencil draws it.
  final Rx<ActiveMinutesPeriod> period = ActiveMinutesPeriod.week.obs;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then the day detail while the Day range is picked,
  /// then the week's aim outcomes.
  ActiveMinutesPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return ActiveMinutesPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return ActiveMinutesPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (activeMinutes.value == null) return ActiveMinutesPageState.failed;
    if (_connectivity.offline.value) return ActiveMinutesPageState.offline;
    if (period.value == ActiveMinutesPeriod.day) {
      return ActiveMinutesPageState.dayDetail;
    }
    return aimMet
        ? ActiveMinutesPageState.aimMet
        : ActiveMinutesPageState.weekVs150;
  }

  /// True for the states that draw the number, the bars and the dots.
  bool get showsBody {
    final state = pageState;
    return state == ActiveMinutesPageState.aimMet ||
        state == ActiveMinutesPageState.weekVs150 ||
        state == ActiveMinutesPageState.dayDetail ||
        state == ActiveMinutesPageState.offline;
  }

  int? get moderate => activeMinutes.value?.moderate;

  int? get vigorous => activeMinutes.value?.vigorous;

  /// The day's minutes with vigorous counted twice, the day detail's number.
  int? get weightedDay {
    final moderate = this.moderate;
    final vigorous = this.vigorous;
    if (moderate == null && vigorous == null) return null;
    return (moderate ?? 0) + 2 * (vigorous ?? 0);
  }

  List<ActiveMinutesHour> get hourly => activeMinutes.value?.hourly ?? const [];

  int? get total7 => activeMinutes.value?.total7;

  int get aim => activeMinutes.value?.aim ?? 150;

  /// The minutes of the day that came from heart rate.
  int? get fromHrMin => activeMinutes.value?.fromHrMin;

  /// The day the rolling seven day total reached the aim.
  String? get aimMetOn => activeMinutes.value?.aimMetOn;

  /// The last seven days, oldest first.
  List<ActiveMinutesDaySplit> get days7 =>
      activeMinutes.value?.days7 ?? const [];

  List<ActiveMinutesDayTotal> get series30 =>
      activeMinutes.value?.series30 ?? const [];

  /// Whether the week has at least the aim.
  bool get aimMet {
    final total = total7;
    return total != null && total >= aim;
  }

  /// The weighted minutes still needed for the aim; null once it is met.
  int? get gapToAim {
    final total = total7;
    if (total == null || total >= aim) return null;
    return aim - total;
  }

  /// Moderate plus twice the vigorous minutes of one hour.
  int hourlyWeighted(ActiveMinutesHour hour) =>
      hour.moderate + 2 * hour.vigorous;

  /// The weighted minutes that fill a bar, the fixed scale OpenPencil draws the
  /// strip at.
  static const int barFullScale = 40;

  /// The moderate share of one hour's bar height, on the same fixed scale.
  double hourlyModerateFraction(ActiveMinutesHour hour) =>
      (hour.moderate / barFullScale).clamp(0.0, 1.0);

  /// The vigorous share of one hour's bar height; a vigorous minute counts
  /// twice.
  double hourlyVigorousFraction(ActiveMinutesHour hour) =>
      (2 * hour.vigorous / barFullScale).clamp(0.0, 1.0);

  /// The seven bars, oldest first, each sized on the fixed scale.
  List<ActiveMinutesBar> get bars7 => [
    for (final day in days7)
      ActiveMinutesBar(
        dayKey: day.dayKey,
        moderate: day.moderate ?? 0,
        vigorous: day.vigorous ?? 0,
        weighted: (day.moderate ?? 0) + 2 * (day.vigorous ?? 0),
        moderateShare: _share(day.moderate ?? 0, day.vigorous ?? 0, false),
        vigorousShare: _share(day.moderate ?? 0, day.vigorous ?? 0, true),
        fraction:
            (((day.moderate ?? 0) + 2 * (day.vigorous ?? 0)) / barFullScale)
                .clamp(0.0, 1.0),
        isSelectedDay: day.dayKey == dayKey.value,
      ),
  ];

  /// The 30 dots, oldest first, padded with empty days at the front so the
  /// strip always has 30 slots.
  List<HealthMetricBand?> get dots30 {
    final dots = [
      for (final day in series30) healthMetricBand(day.total7, aim),
    ];
    while (dots.length < 30) {
      dots.insert(0, null);
    }
    return dots;
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  /// `T`, the weekday letter under one bar.
  String dayLetter(String key) {
    try {
      return _letter.format(dayKeyToDate(key));
    } on FormatException {
      return '';
    }
  }

  /// `Sunday`, the day the rolling total reached the aim.
  String? get aimMetWeekday {
    final key = aimMetOn;
    if (key == null) return null;
    try {
      return _weekday.format(dayKeyToDate(key));
    } on FormatException {
      return null;
    }
  }

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  double _share(int moderate, int vigorous, bool vigorousPart) {
    final weighted = moderate + 2 * vigorous;
    if (weighted == 0) return 0;
    return vigorousPart ? 2 * vigorous / weighted : moderate / weighted;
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

  /// Switches between the week total and the day detail. The day's numbers
  /// come with the same reply, so no read follows.
  void selectPeriod(ActiveMinutesPeriod value) => period.value = value;

  /// Reads the day's minutes and the hand note in parallel. A note failure
  /// leaves the note null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    try {
      final day = await _metrics.fetchActiveMinutes(key);
      if (key != dayKey.value) return;
      activeMinutes.value = day;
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
        'Active minutes notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
