import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/clock_thirds.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Night page states OpenPencil draws, picked from the loaded night in this
/// order: loading, error, not worn (no session), no timeline (no known stage),
/// cut timeline (the stage list is truncated), with naps, broken night (three
/// or more wakes) and a good night.
enum NightPageState {
  loading,
  error,

  /// OpenPencil draws a deleted night as dashes and a note, not as the night.
  deleted,
  notWorn,
  cutTimeline,
  noTimeline,
  withNaps,
  brokenNight,
  goodNight,
}

/// One stage bar on the night timeline, as fractions of the track width.
class NightBar {
  const NightBar({required this.kind, required this.left, required this.width});

  final SleepStageKind kind;
  final double left;
  final double width;
}

/// One load's request and its timeout. The timer belongs to the load that
/// started it, so a reply or a timeout from an older load never cancels a
/// newer load's timer.
class _NightRead {
  _NightRead(Duration timeout) {
    _timer = Timer(timeout, () {
      if (!_waiting.isCompleted) {
        _waiting.completeError(TimeoutException('night load timed out'));
      }
    });
  }

  final Completer<SleepDaySummary> _waiting = Completer<SleepDaySummary>();
  late final Timer _timer;

  Future<SleepDaySummary> get future => _waiting.future;

  /// Settles this load with [night], cancelling only its own timer.
  void complete(SleepDaySummary night) {
    _timer.cancel();
    if (!_waiting.isCompleted) _waiting.complete(night);
  }

  /// Settles this load with [error], cancelling only its own timer.
  void fail(Object error, StackTrace stack) {
    _timer.cancel();
    if (!_waiting.isCompleted) _waiting.completeError(error, stack);
  }

  void cancel() => _timer.cancel();
}

/// Day details › Night: the night's score, its stage timeline, the stage
/// minutes, the night's signals, sleep stress and any naps.
class NightController extends GetxController {
  NightController({
    required this.dayKey,
    required TrendsService trends,
    required NotesService notes,
    required SleepService sleep,
    required SyncOrchestratorService sync,
    DateTime Function()? now,
    this.timeout = const Duration(seconds: 15),
  }) : _trends = trends,
       _notes = notes,
       _sleep = sleep,
       _sync = sync,
       _now = now ?? DateTime.now;

  /// The slot for the broken night hand note.
  static const String noteSlot = 'day-details.t4-night';

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The day this page shows.
  final String dayKey;

  /// How long the night request may take before the page shows its error.
  final Duration timeout;

  final TrendsService _trends;
  final NotesService _notes;
  final SleepService _sleep;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  StreamSubscription<String>? _changes;
  Worker? _syncEnded;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  _NightRead? _read;
  final Rxn<SleepDaySummary> summary = Rxn<SleepDaySummary>();

  /// True while the night is drawn from its session alone: the efficiency, the
  /// time in bed, the comparison and the sleep stress are still on their way.
  final RxBool detailsPending = false.obs;

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// This day's entry in the deleted list while its restore window is open.
  final Rxn<DeletedSleep> deletedSleep = Rxn<DeletedSleep>();

  /// The id of the night's main session, as the sleep routes name it. It
  /// comes from the same read as the summary; null when the server sent none.
  String? get sessionId => summary.value?.mainSession?.id;

  /// The server's broken night note, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  @override
  void onInit() {
    super.onInit();
    _changes = _sleep.changes.listen((dayKey) {
      if (dayKey != this.dayKey) return;
      unawaited(load());
    });
    // An accepted upload can bring in last night, so read it again.
    _syncEnded = ever<SyncRunSnapshot>(_sync.run, (run) {
      if (run.outcome is SyncAccepted) unawaited(load(keepShown: true));
    });
    unawaited(load());
  }

  /// Bumped by every [load]; a read that finishes after a newer one started
  /// writes nothing, so two quick edits can never leave the older night shown.
  int _generation = 0;

  /// Reads the night's summary and its hand note. The deleted list is read
  /// only when the night has no main session, the one case it can change.
  ///
  /// With [keepShown], a night already on screen stays there while it is read
  /// again, and stays if that read fails.
  Future<void> load({bool keepShown = false}) async {
    final generation = ++_generation;
    final quiet = keepShown && status.value == LoadStatus.ready;
    if (!quiet) status.value = LoadStatus.loading;
    final notes = _readNotes(generation);
    final read = _NightRead(timeout);
    _read = read;
    try {
      unawaited(
        _trends.sleepDay(dayKey).then(read.complete, onError: read.fail),
      );
      unawaited(_showSession(generation));
      final night = await read.future;
      if (generation != _generation) return;
      if (night.mainSession == null) {
        await _readDeleted(generation);
        if (generation != _generation) return;
      } else {
        deletedSleep.value = null;
      }
      detailsPending.value = false;
      summary.value = night;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      // Nothing more is on its way, so what is missing shows as missing.
      detailsPending.value = false;
      if (quiet) {
        AppLogger.instance.log(
          'Night reload failed',
          tag: 'night',
          error: error,
        );
      } else {
        status.value = LoadStatus.failed;
      }
    } finally {
      read.cancel();
      await notes;
    }
  }

  /// Draws the night from its session while the slower reads are still out.
  /// The full read then replaces it, and reports any failure itself.
  Future<void> _showSession(int generation) async {
    try {
      final night = await _trends.sleepSession(dayKey);
      if (night == null || generation != _generation) return;
      if (status.value != LoadStatus.loading) return;
      detailsPending.value = true;
      summary.value = night;
      status.value = LoadStatus.ready;
    } catch (_) {
      return;
    }
  }

  /// Reads this day's place in the deleted list; a failure leaves the night
  /// shown as it was.
  Future<void> _readDeleted(int generation) async {
    try {
      final list = await _sleep.fetchDeleted();
      if (generation != _generation) return;
      final now = _now().toUtc();
      DeletedSleep? mine;
      for (final item in list.items) {
        if (item.dayKey != dayKey) continue;
        if (!item.restoreUntil.isAfter(now)) continue;
        mine = item;
        break;
      }
      deletedSleep.value = mine;
    } catch (error) {
      AppLogger.instance.log(
        'Night deleted read failed',
        tag: 'night',
        error: error,
      );
    }
  }

  @override
  void onClose() {
    // A read that lands after the page closes writes nothing.
    _generation++;
    _read?.cancel();
    _syncEnded?.dispose();
    unawaited(_changes?.cancel());
    super.onClose();
  }

  /// The page state OpenPencil names, from the loaded data.
  NightPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return NightPageState.loading;
      case LoadStatus.failed:
        return NightPageState.error;
      case LoadStatus.ready:
        break;
    }
    final data = summary.value;
    if (deletedSleep.value != null && data?.mainSession == null) {
      return NightPageState.deleted;
    }
    if (data == null || data.startedAt == null) return NightPageState.notWorn;
    if (!data.stages.any(_isRecorded)) return NightPageState.noTimeline;
    if (data.stagesTruncated) return NightPageState.cutTimeline;
    if (data.napSessions.isNotEmpty) return NightPageState.withNaps;
    if ((data.wakeEvents ?? 0) >= 3) return NightPageState.brokenNight;
    return NightPageState.goodNight;
  }

  /// True while this night may still be running: today, before the waking
  /// hours. A missing night then has not ended yet.
  bool get nightAhead {
    final now = _now();
    final wall = istWallClock(now);
    return dayKey == todayDayKey(now: now) &&
        wall.hour * 60 + wall.minute < wakingStartMin;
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

  /// True for a stage the strap named and that lasted some time.
  static bool _isRecorded(SleepStagePoint stage) =>
      stage.kind != SleepStageKind.unknown && stage.end.isAfter(stage.start);

  /// Where the recorded stages stop on a cut timeline. Null when the timeline
  /// is whole, or when it has no known stage at all.
  DateTime? get stagesUntil {
    final data = summary.value;
    if (data == null || !data.stagesTruncated) return null;
    DateTime? last;
    for (final stage in data.stages) {
      if (!_isRecorded(stage)) continue;
      if (last == null || stage.end.isAfter(last)) last = stage.end;
    }
    return last;
  }

  /// Where [stagesUntil] falls on the session, from 0 at its start to 1 at its
  /// end.
  double? get stagesUntilShare {
    final start = startedAt;
    final end = endedAt;
    final until = stagesUntil;
    if (start == null || end == null || until == null) return null;
    final span = end.difference(start).inSeconds;
    if (span <= 0) return null;
    return (until.difference(start).inSeconds / span).clamp(0.0, 1.0);
  }

  /// The four clock labels under the timeline: the session's start, its two
  /// thirds and its end. Empty when the session has no usable times.
  List<DateTime> get clockTimes {
    final start = startedAt;
    final end = endedAt;
    return start == null || end == null ? const [] : clockThirds(start, end);
  }

  /// The known stages, positioned by their share of the whole session. An
  /// unknown stage leaves its time blank.
  List<NightBar> get bars {
    final start = startedAt;
    final end = endedAt;
    if (start == null || end == null) return const [];
    final span = end.difference(start).inSeconds;
    if (span <= 0) return const [];
    final bars = <NightBar>[];
    for (final stage in stages) {
      if (!_isRecorded(stage)) continue;
      final left = stage.start.difference(start).inSeconds / span;
      final right = stage.end.difference(start).inSeconds / span;
      final from = left.clamp(0.0, 1.0);
      final to = right.clamp(from, 1.0);
      if (to <= from) continue;
      bars.add(NightBar(kind: stage.kind, left: from, width: to - from));
    }
    return bars;
  }

  /// Opens the Night vitals row for this night's day.
  void openVitals() => Get.toNamed<void>(Routes.nightVitals(dayKey));

  Future<void> _readNotes(int generation) async {
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (generation != _generation) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log('Night notes failed', tag: 'night', error: error);
    }
  }
}
