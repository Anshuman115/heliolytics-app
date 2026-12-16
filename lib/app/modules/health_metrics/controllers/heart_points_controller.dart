import 'dart:async';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/metric_band.dart';

/// The Heart points page states OpenPencil draws (`health-metrics/heart-points`).
enum HeartPointsPageState {
  loading,
  failed,
  noneYet,
  offline,
  detail,
  sevenDayTotal,
}

/// One bar of the seven day strip: the day's points and its share of the
/// full bar, which OpenPencil scales at 25 points.
class HeartPointsBar {
  const HeartPointsBar({
    required this.dayKey,
    required this.points,
    required this.fraction,
    required this.isSelectedDay,
  });

  final String dayKey;
  final int points;

  /// The bar's height as a share of [fullScale], from 0 to 1.
  final double fraction;

  /// True for the day the page shows, which OpenPencil draws in the accent.
  final bool isSelectedDay;
}

/// Health metrics › Heart points: the rolling seven day total against the
/// weekly aim, the seven day bars, the sources sheet and the last 30 days.
///
/// Getters only; the view formats them and holds the copy.
class HeartPointsController extends GetxController {
  HeartPointsController({
    required String dayKey,
    required HealthMetricsService metrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _metrics = metrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.heart-points';

  static final DateFormat _clock = DateFormat('HH:mm');
  static final DateFormat _letter = DateFormat('EEEEE');
  static final DateFormat _weekday = DateFormat('EEE');

  final HealthMetricsService _metrics;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows. OpenPencil draws no day nav on this row.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<HeartPointsDay> heartPoints = Rxn<HeartPointsDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// Whether the sources sheet is open over the week.
  final RxBool sourcesOpen = false.obs;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then a week with no points, then the saved copy, then the open sources
  /// sheet, then the week total.
  HeartPointsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return HeartPointsPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return HeartPointsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (heartPoints.value == null) return HeartPointsPageState.failed;
    if ((total7 ?? 0) <= 0) return HeartPointsPageState.noneYet;
    if (_connectivity.offline.value) return HeartPointsPageState.offline;
    if (sourcesOpen.value) return HeartPointsPageState.detail;
    return HeartPointsPageState.sevenDayTotal;
  }

  /// True for the states that draw the number, the bars and the dots.
  bool get showsBody {
    final state = pageState;
    return state == HeartPointsPageState.sevenDayTotal ||
        state == HeartPointsPageState.detail ||
        state == HeartPointsPageState.offline;
  }

  int? get points => heartPoints.value?.points;

  int? get total7 => heartPoints.value?.total7;

  int get aim => heartPoints.value?.aim ?? 100;

  List<HeartPointsSource> get sources => heartPoints.value?.sources ?? const [];

  /// The last seven days, oldest first.
  List<HeartPointsPerDay> get days7 => heartPoints.value?.days7 ?? const [];

  List<HeartPointsDayTotal> get series30 =>
      heartPoints.value?.series30 ?? const [];

  /// The oldest day of the window, the one that drops off tomorrow.
  HeartPointsPerDay? get dropOffDay => days7.isEmpty ? null : days7.first;

  /// Whether the week has at least the aim.
  bool get aimMet {
    final total = total7;
    return total != null && total >= aim;
  }

  /// The points still needed for the aim; null once it is met.
  int? get gapToAim {
    final total = total7;
    if (total == null || total >= aim) return null;
    return aim - total;
  }

  /// The points that fill a bar, the fixed scale OpenPencil draws the strip at.
  static const int barFullScale = 25;

  /// The seven bars, oldest first, each sized on the fixed scale.
  List<HeartPointsBar> get bars7 => [
    for (final day in days7)
      HeartPointsBar(
        dayKey: day.dayKey,
        points: day.points ?? 0,
        fraction: ((day.points ?? 0) / barFullScale).clamp(0.0, 1.0),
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

  /// `T`, the weekday letter under one bar.
  String dayLetter(String key) {
    try {
      return _letter.format(dayKeyToDate(key));
    } on FormatException {
      return '';
    }
  }

  /// `Tue`, the weekday of the day that drops off the window tomorrow; null
  /// when that day has no points to lose.
  String? get dropOffWeekday {
    final day = dropOffDay;
    if (day == null || (day.points ?? 0) <= 0) return null;
    try {
      return _weekday.format(dayKeyToDate(day.dayKey));
    } on FormatException {
      return null;
    }
  }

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

  /// Reads the week's heart points and the hand note in parallel. A note
  /// failure leaves the note null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    try {
      final day = await _metrics.fetchHeartPoints(key);
      if (key != dayKey.value) return;
      heartPoints.value = day;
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

  void openSources() => sourcesOpen.value = true;

  void closeSources() => sourcesOpen.value = false;

  void retry() => unawaited(load());

  Future<void> _readNotes(String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (key == dayKey.value) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Heart points notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
