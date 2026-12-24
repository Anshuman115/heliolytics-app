import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/all_metrics_day.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';

/// The All metrics states OpenPencil draws, named after its frames.
///
/// The getter picks them in this order: [loading], [failedToLoad], [noResults],
/// [searchTyping], [offlineSaved], [groupsCollapsed], [groupedList]. A search
/// wins over the offline banner and the collapse choice because the field is
/// the user's newest action; the offline banner wins over the collapse choice
/// because OpenPencil draws it above the list.
enum AllMetricsPageState {
  groupedList,
  searchTyping,
  noResults,
  groupsCollapsed,
  loading,
  failedToLoad,
  offlineSaved,
}

/// The five groups OpenPencil draws, in order.
enum AllMetricGroup { recovery, sleep, activity, heart, body }

/// The twenty-two rows OpenPencil draws.
enum AllMetricId {
  recovery,
  energy,
  recoveryTime,
  vo2Max,
  sleep,
  regularity,
  disturbances,
  steps,
  heartPoints,
  calories,
  load,
  activeMinutes,
  distance,
  floors,
  onYourFeet,
  heartRate,
  restingHr,
  hrv,
  spo2,
  skinTemp,
  breath,
  stress,
}

/// The row's 10 px status dot.
enum AllMetricBand { good, fair, low }

/// One row group after the search filter: either the whole group matched its
/// title, or only [rows] matched.
class AllMetricGroupView {
  const AllMetricGroupView({
    required this.group,
    required this.rows,
    this.groupMatch = false,
  });

  final AllMetricGroup group;
  final List<AllMetricId> rows;
  final bool groupMatch;
}

/// The All metrics list: one day's summary, the metric detail routes and the
/// search and group controls.
///
/// Labels, units and routes live in the views; the numbers, bands, filtering
/// and state choice live here.
class AllMetricsController extends GetxController {
  AllMetricsController({
    this.dayKey,
    required AllMetricsService service,
    required MetricSeriesService series,
    required NotesService notes,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : _service = service,
       _series = series,
       _notes = notes,
       _auth = auth,
       _connectivity = connectivity,
       _now = now ?? DateTime.now;

  /// The hand note slot this screen reads from the notes route.
  static const String noteSlot = 'today.all-metrics';

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The day the page shows; null uses the local today.
  final String? dayKey;

  final AllMetricsService _service;
  final MetricSeriesService _series;
  final NotesService _notes;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True while the page shows the daily summary and its other rows are still
  /// on their way.
  final RxBool filling = false.obs;
  final Rxn<AllMetricsDay> data = Rxn<AllMetricsDay>();
  final Rxn<HrDetail> hrDetail = Rxn<HrDetail>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final Rxn<DateTime> lastSavedAt = Rxn<DateTime>();

  final RxString query = ''.obs;
  final RxBool searchFocused = false.obs;
  final RxSet<AllMetricGroup> collapsed = <AllMetricGroup>{}.obs;

  String get selectedDayKey => dayKey ?? todayDayKey(now: _now());

  /// `Mon 30 Nov`.
  String get title {
    try {
      return _titleFormat.format(dayKeyToDate(selectedDayKey));
    } on FormatException {
      return selectedDayKey;
    }
  }

  /// The server's hand note for this screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// Hours since the saved copy was fetched; null when the phone has no stamp.
  int? get savedHoursAgo {
    final at = lastSavedAt.value;
    if (at == null) return null;
    final elapsed = _now().difference(at);
    if (elapsed.isNegative) return 0;
    return elapsed.inHours;
  }

  /// The latest heart-rate reading for the day.
  int? get latestHr => hrDetail.value?.latest?.bpm;

  bool get isOffline => _connectivity.offline.value;

  AllMetricsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return AllMetricsPageState.loading;
      case LoadStatus.failed:
        return AllMetricsPageState.failedToLoad;
      case LoadStatus.ready:
        break;
    }
    final q = query.value.trim();
    if (q.isNotEmpty) {
      return visibleGroups.isEmpty
          ? AllMetricsPageState.noResults
          : AllMetricsPageState.searchTyping;
    }
    if (isOffline) return AllMetricsPageState.offlineSaved;
    if (collapsed.length == AllMetricGroup.values.length) {
      return AllMetricsPageState.groupsCollapsed;
    }
    return AllMetricsPageState.groupedList;
  }

  /// The groups and rows left by the search, in OpenPencil's order. Groups
  /// whose rows are all hidden by an unserved route are dropped.
  List<AllMetricGroupView> get visibleGroups {
    final q = query.value.trim().toLowerCase();
    if (q.isEmpty) {
      final groups = <AllMetricGroupView>[];
      for (final group in AllMetricGroup.values) {
        final rows = servedRowsOf(group);
        if (rows.isEmpty) continue;
        groups.add(AllMetricGroupView(group: group, rows: rows));
      }
      return groups;
    }
    final named = <AllMetricGroupView>[];
    final matched = <AllMetricGroupView>[];
    for (final group in AllMetricGroup.values) {
      final rows = servedRowsOf(group);
      if (rows.isEmpty) continue;
      if (group.name.contains(q)) {
        named.add(
          AllMetricGroupView(group: group, rows: rows, groupMatch: true),
        );
        continue;
      }
      final matches = [
        for (final id in rows)
          if (_searchText(id).contains(q)) id,
      ];
      if (matches.isNotEmpty) {
        matched.add(AllMetricGroupView(group: group, rows: matches));
      }
    }
    return [...named, ...matched];
  }

  /// The rows one group shows for the loaded day: its own rows minus those
  /// whose source route the server does not serve yet.
  List<AllMetricId> servedRowsOf(AllMetricGroup group) =>
      rowsOf(group).where(isServed).toList();

  /// True when the row's source object is present, so the row can draw. Until
  /// the whole day is loaded every row is considered served.
  bool isServed(AllMetricId id) {
    final day = data.value;
    if (day == null || filling.value) return true;
    return switch (id) {
      AllMetricId.energy => day.energy != null,
      AllMetricId.recoveryTime => day.recoveryTime != null,
      AllMetricId.vo2Max => day.vo2Max != null,
      AllMetricId.heartPoints => day.heartPoints != null,
      AllMetricId.activeMinutes => day.activeMinutes != null,
      AllMetricId.distance => day.distance != null,
      AllMetricId.floors => day.floors != null,
      AllMetricId.onYourFeet => day.onYourFeet != null,
      _ => true,
    };
  }

  /// The rows one group holds, whether or not it is collapsed.
  static List<AllMetricId> rowsOf(AllMetricGroup group) => switch (group) {
    AllMetricGroup.recovery => const [
      AllMetricId.recovery,
      AllMetricId.energy,
      AllMetricId.recoveryTime,
      AllMetricId.vo2Max,
    ],
    AllMetricGroup.sleep => const [
      AllMetricId.sleep,
      AllMetricId.regularity,
      AllMetricId.disturbances,
    ],
    AllMetricGroup.activity => const [
      AllMetricId.steps,
      AllMetricId.heartPoints,
      AllMetricId.calories,
      AllMetricId.load,
      AllMetricId.activeMinutes,
      AllMetricId.distance,
      AllMetricId.floors,
      AllMetricId.onYourFeet,
    ],
    AllMetricGroup.heart => const [
      AllMetricId.heartRate,
      AllMetricId.restingHr,
      AllMetricId.hrv,
    ],
    AllMetricGroup.body => const [
      AllMetricId.spo2,
      AllMetricId.skinTemp,
      AllMetricId.breath,
      AllMetricId.stress,
    ],
  };

  /// Every row in OpenPencil's order.
  static List<AllMetricId> get allRows => [
    for (final group in AllMetricGroup.values) ...rowsOf(group),
  ];

  /// True when every group is closed and the top action would reopen them.
  bool get allCollapsed => collapsed.length == AllMetricGroup.values.length;

  bool isCollapsed(AllMetricGroup group) => collapsed.contains(group);

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the day summary, the detail routes, the latest heart rate and the
  /// saved stamp together. The hand note fails on its own.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    filling.value = false;
    data.value = null;
    hrDetail.value = null;
    dayNotes.value = null;
    final notes = _readNotes();
    try {
      final day = selectedDayKey;
      final reads = Future.wait<Object?>([
        _service.fetchDay(day),
        _series.fetchHrDetail(day),
        _auth.readLastFetchAt(),
      ], eagerError: true);
      unawaited(_showSummary(day));
      final results = await reads;
      filling.value = false;
      data.value = results[0] as AllMetricsDay;
      hrDetail.value = results[1] as HrDetail;
      lastSavedAt.value = results[2] as DateTime?;
      status.value = LoadStatus.ready;
    } catch (_) {
      filling.value = false;
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  /// Draws the daily summary's rows while the slower reads are still out. The
  /// full read then replaces it, and reports any failure itself.
  Future<void> _showSummary(String day) async {
    try {
      final summary = await _service.fetchSummary(day);
      if (summary == null || status.value != LoadStatus.loading) return;
      filling.value = true;
      data.value = summary;
      status.value = LoadStatus.ready;
    } catch (_) {
      return;
    }
  }

  /// The formatted value for a row, or null when the day has none.
  String? valueFor(AllMetricId id) {
    final day = data.value;
    if (day == null) return null;
    final distanceM = day.distance?.totalM;
    return switch (id) {
      AllMetricId.recovery => _int(day.day?.readiness),
      AllMetricId.energy => _int(day.energy?.now),
      AllMetricId.recoveryTime => _int(day.recoveryTime?.hoursLeft),
      AllMetricId.vo2Max => _decimal(day.vo2Max?.value),
      AllMetricId.sleep => _int(day.day?.sleepScore),
      AllMetricId.regularity => _int(day.regularity.index),
      AllMetricId.disturbances => _decimal(day.breathing.perHour),
      AllMetricId.steps => _int(day.day?.steps),
      AllMetricId.heartPoints => _int(day.heartPoints?.points),
      AllMetricId.calories => _int(day.day?.dayCaloriesKcal),
      AllMetricId.load => _decimal(day.day?.trainingLoad),
      AllMetricId.activeMinutes => _int(_activeMinutes(day)),
      AllMetricId.distance => _decimal(
        distanceM == null ? null : distanceInChosenUnit(distanceM / 1000),
      ),
      AllMetricId.floors => _int(day.floors?.total),
      AllMetricId.onYourFeet => _onYourFeet(day.onYourFeet?.totals?.onFeetMin),
      AllMetricId.heartRate => _int(latestHr),
      AllMetricId.restingHr => _int(day.day?.restingHr?.round()),
      AllMetricId.hrv => _int(day.day?.hrvRmssd?.round()),
      AllMetricId.spo2 => _decimal(day.day?.spo2Avg),
      AllMetricId.skinTemp => _signed(day.day?.skinTempDeviationC),
      AllMetricId.breath => _decimal(day.day?.respRate),
      AllMetricId.stress => _int(day.day?.stressAvg?.round()),
    };
  }

  /// The row's dot from OpenPencil's bands. A missing value has no dot.
  AllMetricBand? bandFor(AllMetricId id) {
    final day = data.value;
    if (day == null) return null;
    final distanceM = day.distance?.totalM;
    final value = switch (id) {
      AllMetricId.recovery => day.day?.readiness?.toDouble(),
      AllMetricId.energy => day.energy?.now?.toDouble(),
      AllMetricId.recoveryTime => day.recoveryTime?.hoursLeft?.toDouble(),
      AllMetricId.vo2Max => day.vo2Max?.value,
      AllMetricId.sleep => day.day?.sleepScore?.toDouble(),
      AllMetricId.regularity => day.regularity.index?.toDouble(),
      AllMetricId.disturbances => day.breathing.perHour,
      AllMetricId.steps => day.day?.steps?.toDouble(),
      AllMetricId.heartPoints => day.heartPoints?.points?.toDouble(),
      AllMetricId.calories => day.day?.dayCaloriesKcal?.toDouble(),
      AllMetricId.load => day.day?.trainingLoad,
      AllMetricId.activeMinutes => _activeMinutes(day)?.toDouble(),
      AllMetricId.distance => distanceM == null ? null : distanceM / 1000,
      AllMetricId.floors => day.floors?.total?.toDouble(),
      AllMetricId.onYourFeet => day.onYourFeet?.totals?.onFeetMin?.toDouble(),
      AllMetricId.heartRate => latestHr?.toDouble(),
      AllMetricId.restingHr => day.day?.restingHr,
      AllMetricId.hrv => day.day?.hrvRmssd,
      AllMetricId.spo2 => day.day?.spo2Avg,
      AllMetricId.skinTemp => day.day?.skinTempDeviationC,
      AllMetricId.breath => day.day?.respRate,
      AllMetricId.stress => day.day?.stressAvg,
    };
    if (value == null) return null;
    return _bandFor(id, value);
  }

  void setQuery(String value) {
    query.value = value;
    searchFocused.value = true;
  }

  void clearQuery() {
    query.value = '';
    searchFocused.value = false;
  }

  /// Opens the keyboard; the field is only live once the day has loaded.
  void focusSearch() {
    if (status.value == LoadStatus.ready) searchFocused.value = true;
  }

  void unfocusSearch() => searchFocused.value = false;

  void insertText(String value) {
    query.value = '${query.value}$value';
  }

  void backspace() {
    final current = query.value;
    if (current.isEmpty) return;
    query.value = current.substring(0, current.length - 1);
  }

  void toggleGroup(AllMetricGroup group) {
    if (!collapsed.add(group)) collapsed.remove(group);
  }

  /// The chevrons-up-down action: close every group, or open them all.
  void toggleAllGroups() {
    if (allCollapsed) {
      collapsed.clear();
    } else {
      collapsed.assignAll(AllMetricGroup.values);
    }
  }

  static int? _activeMinutes(AllMetricsDay day) {
    final active = day.activeMinutes;
    if (active == null) return null;
    final moderate = active.moderate;
    final vigorous = active.vigorous;
    if (moderate == null && vigorous == null) return null;
    return (moderate ?? 0) + (vigorous ?? 0);
  }

  static String _searchText(AllMetricId id) {
    final buffer = StringBuffer();
    for (var index = 0; index < id.name.length; index++) {
      final char = id.name[index];
      final upper = char.toUpperCase() == char && char.toLowerCase() != char;
      if (upper && index > 0 && buffer.isNotEmpty) buffer.write(' ');
      buffer.write(char.toLowerCase());
    }
    return buffer.toString();
  }

  static String? _int(int? value) =>
      value == null ? null : NumberFormat.decimalPattern('en_US').format(value);

  /// `9 h 40` for 580 minutes; under an hour just the minutes.
  static String? _onYourFeet(int? minutes) {
    if (minutes == null) return null;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$rest';
    return '$hours h ${rest.toString().padLeft(2, '0')}';
  }

  static String? _decimal(double? value) {
    if (value == null) return null;
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  static String? _signed(double? value) {
    if (value == null) return null;
    final text = _decimal(value.abs())!;
    return value < 0 ? '-$text' : '+$text';
  }

  static AllMetricBand _bandFor(AllMetricId id, double value) => switch (id) {
    AllMetricId.recovery => _higherIsBetter(value, 70, 40),
    AllMetricId.energy => _higherIsBetter(value, 80, 40),
    AllMetricId.recoveryTime =>
      value <= 0
          ? AllMetricBand.good
          : (value <= 24 ? AllMetricBand.fair : AllMetricBand.low),
    AllMetricId.vo2Max => _higherIsBetter(value, 40, 30),
    AllMetricId.sleep => _higherIsBetter(value, 80, 60),
    AllMetricId.regularity => _higherIsBetter(value, 80, 60),
    AllMetricId.disturbances => _lowerIsBetter(value, 5, 10),
    AllMetricId.steps => _higherIsBetter(value, 8000, 4000),
    AllMetricId.heartPoints => _higherIsBetter(value, 40, 20),
    AllMetricId.calories => _higherIsBetter(value, 2000, 1000),
    AllMetricId.load => _higherIsBetter(value, 14, 7),
    AllMetricId.activeMinutes => _higherIsBetter(value, 30, 15),
    AllMetricId.distance => _higherIsBetter(value, 5, 2),
    AllMetricId.floors => _higherIsBetter(value, 10, 5),
    AllMetricId.onYourFeet => _higherIsBetter(value, 480, 180),
    AllMetricId.heartRate => _inRange(value, 50, 100),
    AllMetricId.restingHr => _inRange(value, 50, 60),
    AllMetricId.hrv => _higherIsBetter(value, 50, 30),
    AllMetricId.spo2 => _higherIsBetter(value, 95, 90),
    AllMetricId.skinTemp => _lowerIsBetter(value.abs(), 0.5, 1),
    AllMetricId.breath => _inRange(value, 12, 16),
    AllMetricId.stress => _lowerIsBetter(value, 40, 70),
  };

  static AllMetricBand _higherIsBetter(
    double value,
    double good,
    double fair,
  ) => value >= good
      ? AllMetricBand.good
      : (value >= fair ? AllMetricBand.fair : AllMetricBand.low);

  static AllMetricBand _lowerIsBetter(double value, double good, double fair) =>
      value <= good
      ? AllMetricBand.good
      : (value <= fair ? AllMetricBand.fair : AllMetricBand.low);

  static AllMetricBand _inRange(double value, double low, double high) =>
      value >= low && value <= high ? AllMetricBand.good : AllMetricBand.fair;

  Future<void> _readNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(selectedDayKey);
    } catch (error) {
      AppLogger.instance.log(
        'All metrics notes failed',
        tag: 'all-metrics',
        error: error,
      );
    }
  }
}
