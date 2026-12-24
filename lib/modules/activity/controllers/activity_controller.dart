import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/activity_origin.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The states OpenPencil draws for one workout (`day-details/activity`).
enum ActivityState {
  loading,
  error,
  unavailable,
  noDetail,
  noHr,
  noZones,
  noKeyStats,
  loaded,
}

/// One heart-rate zone tile: the ordinal, its share of the workout and the
/// bpm range its lower bound opens.
class ActivityZoneTile {
  const ActivityZoneTile({
    required this.index,
    required this.percentText,
    required this.rangeText,
    required this.timeText,
    required this.isEmpty,
  });

  final int index;
  final String percentText;
  final String rangeText;
  final String timeText;

  /// An empty zone draws its share in the dim tone.
  final bool isEmpty;
}

/// One key stat tile: the caption's wire name and the formatted value with an
/// optional unit. The view supplies the caption copy and the unit's look.
class ActivityStat {
  const ActivityStat({required this.name, required this.value, this.unit});

  final String name;
  final String value;
  final String? unit;
}

/// One activity of the day, with its recorded detail when the strap saved one.
class ActivityController extends GetxController {
  ActivityController({
    required this.dayKey,
    required ActivitiesService activities,
    required MetricSeriesService series,
    required NotesService notes,
    required HrZonesService zones,
    required RecoveryTimeSummaryService recovery,
    this.activity,
  }) : _activities = activities,
       _series = series,
       _notes = notes,
       _zones = zones,
       _recovery = recovery;

  /// The day the workout belongs to.
  final String dayKey;

  /// The row the page was opened for. Null reads the day's workout instead,
  /// which is how the Activity tab and a bare link reach the page.
  final ActivityMetric? activity;

  final ActivitiesService _activities;
  final MetricSeriesService _series;
  final NotesService _notes;
  final HrZonesService _zones;
  final RecoveryTimeSummaryService _recovery;

  /// The personal max and zone starts the ZONES card draws.
  final zoneProfile = Rxn<HrZoneProfile>();

  final status = LoadStatus.loading.obs;

  /// The server's handwritten lines for the day. Null when the request failed
  /// or has not answered yet; the screen still draws without them.
  final dayNotes = Rxn<DayNotes>();

  /// The workout the page draws.
  final selected = Rxn<ActivityMetric>();

  /// The workout's recorded detail; null when the strap saved the summary
  /// only.
  final detail = Rxn<ActivityDetail>();

  /// The day's recovery windows, read once the detail has loaded; null while
  /// unread or when the read failed.
  final recoverySummary = Rxn<RecoveryTimeSummary>();

  /// The day's heart rate inside the workout's span, for the chart.
  final RxList<HeartRateSample> samples = <HeartRateSample>[].obs;

  int _generation = 0;
  StreamSubscription<String>? _activityChanges;

  @override
  void onInit() {
    super.onInit();
    _activityChanges = _activities.changes.listen((changed) {
      if (changed != dayKey) return;
      unawaited(load());
    });
    zoneProfile.value = _zones.current.value;
    if (zoneProfile.value == null) {
      unawaited(
        _zones.resolve().then((profile) {
          zoneProfile.value = profile;
        }),
      );
    }
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_activityChanges?.cancel());
    super.onClose();
  }

  /// Reads the day's workout, its detail and the heart rate it covers.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    detail.value = null;
    recoverySummary.value = null;
    dayNotes.value = null;
    samples.clear();
    final notesLoad = _loadNotes();
    try {
      final row = activity ?? _pick(await _activities.fetchDay(dayKey));
      if (generation != _generation) return;
      selected.value = row;
      // A row without a server id has no address on the detail route, so the
      // page draws its summary only.
      final id = row?.id;
      if (row == null || !row.hasDetail || id == null) {
        status.value = LoadStatus.ready;
        return;
      }
      final heartRate = _readHeartRate();
      final recorded = await _activities.fetchDetail(id);
      final dayHeartRate = await heartRate;
      if (generation != _generation) return;
      detail.value = recorded;
      samples.assignAll(_window(dayHeartRate));
      status.value = LoadStatus.ready;
      await _loadRecovery(generation);
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    } finally {
      await notesLoad;
    }
  }

  /// The day's heart rate for the chart. A failure is logged and leaves the
  /// chart empty, so it never fails the page.
  Future<List<HeartRateSample>> _readHeartRate() async {
    try {
      return await _series.fetchHeartRateForDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Activity heart rate did not load',
        tag: 'activity',
        error: error,
      );
      return const <HeartRateSample>[];
    }
  }

  /// Hours this workout needs to recover: its window from the recovery
  /// summary, else the detail's own value. Null when neither is served.
  int? get recoveryHours => recoveryHoursFor(
    id: detail.value?.id,
    detailHours: detail.value?.recoveryHours,
    summary: recoverySummary.value,
  );

  /// Beats per minute the heart rate fell in the first minute after the
  /// workout; null when the server sent none.
  int? get hrDropBpm => detail.value?.hrDropBpm;

  /// The server's word for [hrDropBpm]; null when none was served.
  String? get hrDropLabel => detail.value?.hrDropLabel;

  /// Reads the recovery summary. A failure is logged and leaves the summary
  /// null, so the page falls back to the detail's own hours; a reply from an
  /// older load is dropped.
  Future<void> _loadRecovery(int generation) async {
    try {
      final summary = await _recovery.fetchDay(dayKey);
      if (generation != _generation) return;
      recoverySummary.value = summary;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Activity recovery did not load',
        tag: 'activity',
        error: error,
      );
    }
  }

  /// The server's line for this workout, or null when it sent none.
  String? get note {
    final id = selected.value?.id;
    if (id == null) return null;
    return dayNotes.value?.text('day-details.activity.$id');
  }

  /// Reads the day's notes beside the screen's own request. A failure is
  /// logged and leaves the notes null, so it never fails the screen.
  Future<void> _loadNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Notes did not load',
        tag: 'activity',
        error: error,
      );
    }
  }

  /// The page state OpenPencil names, from the loaded data.
  ActivityState get state {
    switch (status.value) {
      case LoadStatus.loading:
        return ActivityState.loading;
      case LoadStatus.failed:
        return ActivityState.error;
      case LoadStatus.ready:
        break;
    }
    final row = selected.value;
    if (row == null) return ActivityState.unavailable;
    final recorded = detail.value;
    if (!row.hasDetail || recorded == null || !recorded.hasDetail) {
      return ActivityState.noDetail;
    }
    if (avgHr == null) return ActivityState.noHr;
    if (zoneTiles.isEmpty) return ActivityState.noZones;
    if (!hasKeyStats) return ActivityState.noKeyStats;
    return ActivityState.loaded;
  }

  /// The workout's name.
  String get title => detail.value?.title ?? selected.value?.title ?? '';

  ActivityKind? get kind => detail.value?.kind ?? selected.value?.kind;

  /// The phone catalog sport id, when the row or detail carries one.
  String? get sportId => detail.value?.sportId ?? selected.value?.sportId;

  /// Where this workout came from, from its server id. The Activity page
  /// labels manual, phone, strap and auto sessions with this one rule.
  ActivityOrigin get origin =>
      activityOrigin(id: detail.value?.id ?? selected.value?.id);

  /// The strap sport type; 0 for phone and manual rows.
  int? get sportType => detail.value?.sportType ?? selected.value?.sportType;

  /// True for a mind and body session, which draws the fixed note whatever
  /// its data.
  bool get isYoga =>
      activityIsMind(title: title, sportId: sportId, sportType: sportType ?? 0);

  DateTime? get startedAt =>
      detail.value?.startedAt ?? selected.value?.startedAt;

  DateTime? get endedAt => detail.value?.endedAt ?? selected.value?.endedAt;

  int? get durationSec =>
      detail.value?.durationSec ?? selected.value?.durationSec;

  int? get avgHr => detail.value?.avgHr ?? selected.value?.avgHr;

  int? get maxHr => detail.value?.maxHr ?? selected.value?.maxHr;

  int? get minHr => detail.value?.minHr ?? selected.value?.minHr;

  int? get calories => detail.value?.calories ?? selected.value?.calories;

  int? get steps => selected.value?.steps;

  /// `7:10–7:52` on the IST wall clock.
  String get spanText {
    final start = startedAt;
    final end = endedAt;
    if (start == null || end == null) return '';
    return '${formatWallClock(istWallClock(start), padHour: false)}'
        '\u2013${formatWallClock(istWallClock(end), padHour: false)}';
  }

  /// `07:10` for the summary rows.
  String get startedText => _rowClock(startedAt);

  /// `07:52` for the summary rows.
  String get endedText => _rowClock(endedAt);

  /// `42:18`.
  String get durationText => _clockText(durationSec);

  /// `148`.
  String? get avgHrText => _number(avgHr);

  /// `176`.
  String? get maxHrText => _number(maxHr);

  /// `98`.
  String? get minHrText => _number(minHr);

  /// The chart's bpm axis: the workout's min and max heart rate, which the
  /// labels under the chart name. Null falls back to the samples' own range.
  (double, double)? get chartBounds {
    final low = minHr;
    final high = maxHr;
    if (low == null || high == null || high <= low) return null;
    return (low.toDouble(), high.toDouble());
  }

  bool get hasKeyStats =>
      maxHr != null || minHr != null || calories != null || steps != null;

  /// The key stat tiles. A missing heart rate or calorie value draws as a dash
  /// with no unit line; the steps tile is left out when the strap counted none
  /// for the sport.
  List<ActivityStat> get stats => [
    ActivityStat(
      name: 'max_hr',
      value: maxHrText ?? _dash,
      unit: maxHr == null ? null : 'bpm',
    ),
    ActivityStat(
      name: 'min_hr',
      value: minHrText ?? _dash,
      unit: minHr == null ? null : 'bpm',
    ),
    ActivityStat(name: 'kcal', value: _number(calories) ?? _dash),
    if (_number(steps) case final steps?)
      ActivityStat(name: 'steps', value: steps),
  ];

  /// The six zone tiles, ascending; empty until the detail arrives.
  List<ActivityZoneTile> get zoneTiles {
    final zones = [...?detail.value?.zones]
      ..sort((a, b) => a.zone.compareTo(b.zone));
    if (zones.isEmpty) return const [];
    final total = zones.fold<int>(0, (sum, zone) => sum + zone.sec);
    if (total <= 0) return const [];
    final bounds = _zoneBounds();
    return [
      for (final zone in zones)
        ActivityZoneTile(
          index: zone.zone,
          percentText: '${(100 * zone.sec / total).round()}%',
          rangeText: _range(bounds, zone.zone),
          timeText: '${zone.sec ~/ 60}m',
          isEmpty: zone.sec <= 0,
        ),
    ];
  }

  static const String _dash = '\u2014';

  /// Opens Edit workout to trim the recorded workout's times.
  void openEdit() {
    final loaded = detail.value;
    final id = loaded?.id ?? selected.value?.id;
    if (loaded == null || id == null) return;
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.trim(
        id: id,
        dayKey: loaded.dayKey,
        start: loaded.startedAt,
        end: loaded.endedAt,
        recordedStart: loaded.originalStart,
        recordedEnd: loaded.originalEnd,
        samples: samples.toList(),
      ),
    );
  }

  /// Opens the heart-rate zones, then reads the page again with them.
  Future<void> editZones() async {
    await Get.toNamed<void>(Routes.hrZones);
    await load();
  }

  /// Closes the page: back where it came from, or the day it belongs to.
  void close() {
    if (Get.key.currentState?.canPop() ?? false) {
      Get.back();
      return;
    }
    openDay();
  }

  /// Opens the day the workout belongs to.
  void openDay() => Get.offNamed(Routes.day(dayKey));

  static String _clockText(int? seconds) =>
      seconds == null ? _dash : formatClockDuration(seconds);

  static String? _number(int? value) =>
      value == null ? null : formatStepCount(value);

  static String _rowClock(DateTime? instant) =>
      instant == null ? _dash : formatWallClock(istWallClock(instant));

  /// Zone lower bounds from the personal profile: rest below the first zone,
  /// then the five starts. OpenPencil draws six tiles.
  List<int> _zoneBounds() {
    final model =
        zoneProfile.value?.model ??
        const HrZoneModel(maxHr: defaultMaxHrFallback);
    return [0, for (var zone = 1; zone <= 5; zone++) model.startBpm(zone)];
  }

  static String _range(List<int> bounds, int index) {
    if (index <= 0) return '<${bounds[1]}';
    if (index >= bounds.length - 1) return '${bounds[index]}+';
    return '${bounds[index]}\u2013${bounds[index + 1] - 1}';
  }

  /// The day's workout, or the first activity when the day recorded none.
  static ActivityMetric? _pick(List<ActivityMetric> activities) {
    if (activities.isEmpty) return null;
    final sorted = [...activities]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    for (final activity in sorted) {
      if (activity.kind == ActivityKind.workout) return activity;
    }
    return sorted.first;
  }

  List<HeartRateSample> _window(List<HeartRateSample> all) {
    final start = startedAt;
    final end = endedAt;
    if (start == null || end == null) return const [];
    return [
      for (final sample in all)
        if (!sample.sampledAt.isBefore(start) && !sample.sampledAt.isAfter(end))
          sample,
    ];
  }
}
