import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Recovery contributors page states OpenPencil draws
/// (`health-metrics/recovery-contributors`). The loaded state is [nine], after
/// its nine contributors.
enum RecoveryContributorsPageState {
  nine,
  someMissing,
  loading,
  failed,
  offline,
  oneDetail,
}

/// One contributor row as the list draws it: the served value, its state word
/// and the baseline the detail card reads.
class ContributorRow {
  const ContributorRow({
    required this.name,
    this.value,
    this.effect,
    this.n,
    this.nights,
    this.center,
    this.sd,
    this.series7 = const [],
  });

  /// The wire name, which the view maps to its label and fixed unit.
  final String name;

  /// The value the row prints. For `sleep` and `hrv_balance` this is the
  /// asleep duration in minutes, not the served component value.
  final double? value;

  /// The served state word; null draws no state.
  final ContributorEffect? effect;

  /// The nights counted into the baseline.
  final int? n;

  /// The size of the rolling window on `hrv_balance`.
  final int? nights;

  /// The baseline center and spread, in the value's own unit.
  final double? center;
  final double? sd;

  /// The seven nightly values the detail chart draws, oldest first.
  final List<double?> series7;

  bool get hasReading => value != null;

  /// True when the row has no reading yet and its counted nights are below
  /// the seven-night detail window.
  bool get isLearning =>
      !hasReading &&
      n != null &&
      n! < RecoveryContributorsController.learningNights;
}

/// Health metrics › Recovery contributors: the day's readiness score, its
/// nine contributors in OpenPencil's order and the detail card for one of them.
///
/// The rows come from `readinessComponents` on the day's daily metrics. The
/// server sets each contributor's `effect`; the app never derives it from `z`.
/// The `sleep` and `hrv_balance` rows print the asleep duration instead of the
/// served component value: last night's `sleepMins` and the mean of
/// `sleepMins` over the seven days ending on the selected day.
///
/// The `skin_temp` row is served as an absolute temperature, but its usual band
/// is a deviation from the user's own baseline. The row therefore prints the
/// day's `skinTempDeviationC` and its seven-night series is the deviations of
/// the seven days ending on the selected day; a day without one stays a gap.
class RecoveryContributorsController extends GetxController {
  RecoveryContributorsController({
    required String dayKey,
    required DailyMetricsService metrics,
    required YourNormalService normal,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _metrics = metrics,
       _normal = normal,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.recovery-contributors';

  /// The nine contributors in the order OpenPencil draws them.
  static const List<String> contributorOrder = [
    'hrv',
    'sleeping_hr',
    'sleep',
    'hrv_balance',
    'skin_temp',
    'resp_rate',
    'load',
    'blood_oxygen',
    'heart_settled',
  ];

  /// The rows the screen accounts for, shown as `n of 9`.
  static const int contributorCount = 9;

  /// The nights the detail chart and the learning row count.
  static const int learningNights = 7;

  /// The row whose value is last night's asleep duration.
  static const String lastNightRow = 'sleep';

  /// The row whose value is the seven-day asleep duration mean.
  static const String recentSleepRow = 'hrv_balance';

  /// The row read as a deviation from the user's own baseline, drawn around
  /// zero.
  static const String deviationRow = 'skin_temp';

  /// The usual-band signal each contributor reads, from `GET /api/your-normal`.
  /// A contributor missing here has no usual band and draws none.
  static const Map<String, String> normalSignalByContributor = {
    'hrv': 'hrv',
    'sleeping_hr': 'rhr',
    'resp_rate': 'breath',
    'skin_temp': 'temp',
  };

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  final DailyMetricsService _metrics;
  final YourNormalService _normal;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<DayMetric> day = Rxn<DayMetric>();
  final Rxn<YourNormal> yourNormal = Rxn<YourNormal>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The contributor whose detail card is open, or null for the list.
  final RxnString detailName = RxnString();

  /// The seven days this load read, oldest first.
  List<DayMetric> _window = const [];

  /// Drops every write from a load that a newer load replaced.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The day's readiness score, served and never computed here.
  int? get readiness => day.value?.readiness;

  /// The server's verdict for the day.
  Verdict? get verdict => day.value?.verdict;

  /// The contributor rows the server sent, in OpenPencil's order. A name the server
  /// does not send is hidden.
  List<ContributorRow> get rows {
    final components =
        day.value?.readinessComponents?.contributors ??
        const <ReadinessContributor>[];
    final byName = <String, ReadinessContributor>{
      for (final component in components) component.name: component,
    };
    final result = <ContributorRow>[];
    for (final name in contributorOrder) {
      final component = byName[name];
      if (component == null) continue;
      result.add(
        ContributorRow(
          name: name,
          value: _valueFor(name, component),
          effect: component.effect,
          n: component.n,
          nights: component.nights,
          center: component.center,
          sd: component.sd,
          series7: name == deviationRow
              ? _deviationSeries()
              : component.series7 ?? const [],
        ),
      );
    }
    return result;
  }

  /// The rows that have a reading, shown as `n of 9`.
  int get servedCount => rows.where((row) => row.hasReading).length;

  /// The rows the page accounts for.
  int get of => contributorCount;

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then the open detail, then whether every contributor
  /// the server sent has a reading. A name the server does not send yet is
  /// hidden and leaves the nine state, so the list can show seven rows.
  RecoveryContributorsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return RecoveryContributorsPageState.loading;
      case LoadStatus.failed:
        return RecoveryContributorsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (day.value == null) return RecoveryContributorsPageState.failed;
    if (_connectivity.offline.value) {
      return RecoveryContributorsPageState.offline;
    }
    if (detailRow != null) return RecoveryContributorsPageState.oneDetail;
    if (rows.isEmpty || rows.any((row) => !row.hasReading)) {
      return RecoveryContributorsPageState.someMissing;
    }
    return RecoveryContributorsPageState.nine;
  }

  /// The row the detail card is open on, or null.
  ContributorRow? get detailRow {
    final name = detailName.value;
    if (name == null) return null;
    for (final row in rows) {
      if (row.name == name) return row;
    }
    return null;
  }

  /// The opened contributor's usual-band signal, or null when the contributor
  /// has no signal or the signal read failed.
  YourNormalSignal? get detailSignal {
    final row = detailRow;
    if (row == null) return null;
    final id = normalSignalByContributor[row.name];
    return id == null ? null : yourNormal.value?.signal(id);
  }

  /// The weekday numbers behind the opened series, oldest first.
  List<int> get detailWeekdays {
    final count = detailRow?.series7.length ?? 0;
    if (count == 0) return const [];
    try {
      final day = dayKeyToDate(dayKey.value);
      return [
        for (var index = count - 1; index >= 0; index--)
          day.subtract(Duration(days: index)).weekday,
      ];
    } on FormatException {
      return const [];
    }
  }

  /// The usual band's bottom edge for the open contributor.
  double? get detailLow => detailSignal?.low;

  /// The usual band's top edge for the open contributor.
  double? get detailHigh => detailSignal?.high;

  /// Where the open contributor's value sits in its usual band, or null when
  /// the value or the band is missing.
  NormalZone? get detailZone {
    final row = detailRow;
    final signal = detailSignal;
    final value = row?.value;
    if (row == null || value == null || signal == null) return null;
    return normalZone(value, signal);
  }

  /// True when the open contributor is read as a deviation around zero.
  bool get detailIsDeviation => detailRow?.name == deviationRow;

  /// Last night's asleep duration, in minutes.
  int? get lastNightSleepMins => day.value?.sleepMins;

  /// Last night's sleep score, served with the day.
  int? get sleepScore => day.value?.sleepScore;

  /// The mean asleep duration over the seven days ending on the selected day,
  /// skipping days with no sleep. Null when none of them has sleep.
  double? get recentSleepMins {
    var total = 0;
    var count = 0;
    for (final entry in _window) {
      final mins = entry.sleepMins;
      if (mins == null) continue;
      total += mins;
      count++;
    }
    return count == 0 ? null : total / count;
  }

  /// True when the phone reports no network; the failed notice reads it to
  /// pick its line.
  bool get phoneOffline => _connectivity.offline.value;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  /// `Mon 30 Nov`, the selected day as the detail caption writes it.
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

  /// Opens the detail card for [name] when that row was served with a
  /// reading.
  void openDetail(String name) {
    for (final row in rows) {
      if (row.name == name && row.hasReading) {
        detailName.value = name;
        return;
      }
    }
  }

  /// Closes the detail card and returns to the list.
  void closeDetail() => detailName.value = null;

  /// Opens Trends on resting heart rate for the selected day.
  Future<void> openRestingHr() => Get.find<ShellNavController>().open(
    NavTab.trends,
    metric: 'rhr',
    dayKey: dayKey.value,
  );

  /// Opens the night page for the selected day.
  void openSleep() => Get.toNamed<void>(Routes.night(dayKey.value));

  /// Reads the seven days ending on the selected day, the day's usual bands
  /// and the hand note in parallel. A note or usual-band failure leaves its
  /// value null and the page loaded.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    yourNormal.value = null;
    // The note describes one day; a note for another day is never shown
    // beside this one's contributors.
    if (dayNotes.value?.dayKey != key) dayNotes.value = null;
    final notes = _readNotes(key, generation);
    final normal = _readNormal(key, generation);
    try {
      final days = await _metrics.fetchRange(from: _windowStart(key), to: key);
      if (!_isCurrent(generation, key)) return;
      _window = days;
      day.value = _dayFor(days, key);
      status.value = LoadStatus.ready;
    } catch (_) {
      if (!_isCurrent(generation, key)) return;
      status.value = LoadStatus.failed;
    }
    if (!_isCurrent(generation, key)) return;
    await normal;
    if (!_isCurrent(generation, key)) return;
    await notes;
  }

  double? _valueFor(String name, ReadinessContributor component) {
    if (name == lastNightRow) return lastNightSleepMins?.toDouble();
    if (name == recentSleepRow) return recentSleepMins;
    if (name == deviationRow) return day.value?.skinTempDeviationC;
    return component.value;
  }

  /// The seven days ending on the selected day, oldest first, as their skin
  /// temperature deviation. A day the window does not hold, or one without a
  /// deviation, is null.
  List<double?> _deviationSeries() {
    final byDay = <String, double?>{
      for (final entry in [..._window, ?day.value])
        entry.dayKey: entry.skinTempDeviationC,
    };
    try {
      return [
        for (var back = learningNights - 1; back >= 0; back--)
          byDay[shiftDayKey(dayKey.value, -back)],
      ];
    } on FormatException {
      return [day.value?.skinTempDeviationC];
    }
  }

  DayMetric? _dayFor(List<DayMetric> days, String key) {
    for (final day in days) {
      if (day.dayKey == key) return day;
    }
    return null;
  }

  String _windowStart(String key) {
    try {
      return shiftDayKey(key, -(learningNights - 1));
    } on FormatException {
      return key;
    }
  }

  bool _isCurrent(int generation, String key) =>
      generation == _generation && key == dayKey.value;

  Future<void> _readNormal(String key, int generation) async {
    try {
      final normal = await _normal.fetchDay(key);
      if (_isCurrent(generation, key)) yourNormal.value = normal;
    } catch (error) {
      if (_isCurrent(generation, key)) yourNormal.value = null;
      AppLogger.instance.log(
        'Recovery contributors usual bands failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<void> _readNotes(String key, int generation) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (_isCurrent(generation, key)) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Recovery contributors notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
