import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Night page states Pen draws, picked from the loaded night in this
/// order: loading, error, not worn (no session), cut timeline (the stage list
/// is truncated), no timeline (no stages), with naps, broken night (three or
/// more wakes) and a good night.
enum NightPageState {
  loading,
  error,
  notWorn,
  cutTimeline,
  noTimeline,
  withNaps,
  brokenNight,
  goodNight,
}

/// One stage bar on the night timeline, as fractions of the track width.
class NightBar {
  const NightBar({
    required this.kind,
    required this.left,
    required this.width,
  });

  final SleepStageKind kind;
  final double left;
  final double width;
}

/// Day details › Night: the night's score, its stage timeline, the stage
/// minutes, the night's signals, sleep stress and any naps.
class NightController extends GetxController {
  NightController({
    required this.dayKey,
    required TrendsService trends,
    required NotesService notes,
    this.timeout = const Duration(seconds: 15),
  }) : _trends = trends,
       _notes = notes;

  /// The slot for the broken night hand note.
  static const String noteSlot = 'day-details.t4-night';

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The day this page shows.
  final String dayKey;

  /// How long the night request may take before the page shows its error.
  final Duration timeout;

  final TrendsService _trends;
  final NotesService _notes;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  Timer? _guard;
  final Rxn<SleepDaySummary> summary = Rxn<SleepDaySummary>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The server's broken night note, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the night's summary and its hand note.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final notes = _readNotes();
    try {
      summary.value = await _guarded();
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  /// Reads the night, giving up after [timeout]. The wait timer is cancelled
  /// when the night arrives and when the controller closes, so a page that
  /// leaves mid request leaves no timer behind.
  Future<SleepDaySummary> _guarded() {
    final waiting = Completer<SleepDaySummary>();
    _guard?.cancel();
    _guard = Timer(timeout, () {
      if (!waiting.isCompleted) {
        waiting.completeError(TimeoutException('night load timed out'));
      }
    });
    _trends.sleepDay(dayKey).then(
      (night) {
        _guard?.cancel();
        if (!waiting.isCompleted) waiting.complete(night);
      },
      onError: (Object error, StackTrace stack) {
        _guard?.cancel();
        if (!waiting.isCompleted) waiting.completeError(error, stack);
      },
    );
    return waiting.future;
  }

  @override
  void onClose() {
    _guard?.cancel();
    super.onClose();
  }

  /// The page state Pen names, from the loaded data.
  NightPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return NightPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return NightPageState.error;
      case LoadStatus.ready:
        break;
    }
    final data = summary.value;
    if (data == null || data.startedAt == null) return NightPageState.notWorn;
    if (data.stagesTruncated) return NightPageState.cutTimeline;
    if (data.stages.isEmpty) return NightPageState.noTimeline;
    if (data.napSessions.isNotEmpty) return NightPageState.withNaps;
    if ((data.wakeEvents ?? 0) >= 3) return NightPageState.brokenNight;
    return NightPageState.goodNight;
  }

  /// Whether the day still reads as a good day: a broken night and a failed
  /// load are off days, every other state is on.
  bool get onState =>
      pageState != NightPageState.brokenNight &&
      pageState != NightPageState.error;

  /// `Mon 30 Nov`.
  String get title {
    try {
      return _titleFormat.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  int? get score => summary.value?.score;

  int? get sleptMins => summary.value?.totalMins;

  int? get efficiencyPct => summary.value?.efficiencyPct;

  /// The sleep score move against the prior 30 days, signed.
  int? get scoreDelta => summary.value?.vsPrior30Score;

  int? get inBedMins => summary.value?.inBedMins;

  int? get wakeEvents => summary.value?.wakeEvents;

  int get naps => summary.value?.naps ?? 0;

  List<SleepSession> get napSessions =>
      summary.value?.napSessions ?? const <SleepSession>[];

  int? get deepMins => summary.value?.deepMins;

  int? get remMins => summary.value?.remMins;

  int? get lightMins => summary.value?.lightMins;

  int? get awakeMins => summary.value?.awakeMins;

  /// The largest stage of the night, the one the stage tracks scale to.
  int? get maxStageMins {
    final values = [
      deepMins,
      remMins,
      lightMins,
      awakeMins,
    ].whereType<int>().toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a > b ? a : b);
  }

  StressZoneBreakdown get sleepStress =>
      summary.value?.sleepStress ?? const StressZoneBreakdown.empty();

  List<SleepStagePoint> get stages =>
      summary.value?.stages ?? const <SleepStagePoint>[];

  DateTime? get startedAt => summary.value?.startedAt;

  DateTime? get endedAt => summary.value?.endedAt;

  /// Where the drawn timeline ends: the last stage of a cut timeline, the
  /// session's end otherwise.
  DateTime? get timelineEnd {
    final data = summary.value;
    if (data == null) return null;
    if (data.stagesTruncated && data.stages.isNotEmpty) {
      return data.stages.last.end;
    }
    return data.endedAt;
  }

  /// The four clock labels under the timeline: the start, the two thirds and
  /// the end.
  List<DateTime> get clockTimes {
    final start = startedAt;
    final end = timelineEnd;
    if (start == null || end == null) return const [];
    final span = end.difference(start).inSeconds;
    if (span <= 0) return const [];
    return [
      start,
      start.add(Duration(seconds: span ~/ 3)),
      start.add(Duration(seconds: span * 2 ~/ 3)),
      end,
    ];
  }

  /// The stage bars, positioned by their share of the drawn night.
  List<NightBar> get bars {
    final start = startedAt;
    final end = timelineEnd;
    if (start == null || end == null) return const [];
    final span = end.difference(start).inSeconds;
    if (span <= 0) return const [];
    final bars = <NightBar>[];
    for (final stage in stages) {
      final left = stage.start.difference(start).inSeconds / span;
      final right = stage.end.difference(start).inSeconds / span;
      final from = left.clamp(0.0, 1.0);
      final to = right.clamp(from, 1.0);
      if (to <= from) continue;
      bars.add(
        NightBar(kind: stage.kind, left: from, width: to - from),
      );
    }
    return bars;
  }

  /// Opens today's Vitals page for this night's day.
  void openVitals() => Get.toNamed<void>(Routes.body(dayKey));

  Future<void> _readNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Night notes failed',
        tag: 'night',
        error: error,
      );
    }
  }
}
