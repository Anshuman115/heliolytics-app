import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/sleep_times.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';

/// The Sleep times states OpenPencil draws, in the order the page picks them.
enum AdjustSleepPageState {
  /// The session is being read.
  loading,

  /// The session read failed, or the route carried no session id.
  error,

  /// OpenPencil 04: the wake handle sits before the bed handle.
  invalidTimes,

  /// OpenPencil 05: the save failed and the edits stay.
  saveFailed,

  /// OpenPencil 03: a save just landed, with its recomputed score.
  saved,

  /// OpenPencil 01: the handles no longer match the strap's times.
  trimming,

  /// OpenPencil 02: a nap whose handles are still the strap's times.
  napTrim,

  /// OpenPencil 00: a night whose handles are still the strap's times.
  trimBar,
}

/// Sleep › Adjust sleep: the two handles that trim a session's times, and the
/// save that makes the server recompute the night.
///
/// The handles are minutes on the session's own axis. Minute zero is the IST
/// midnight that starts the axis, taken from the earlier of the strap's start
/// and the session's start, so a night that crosses midnight keeps one running
/// axis and the end reads past 1440.
///
/// The trim bar also draws the night's heart rate. The page reads the strap's
/// series for every IST day the axis spans, joins them and keeps the part
/// inside the axis; a failed read leaves the line empty and the page ready.
///
/// The page state priority is: loading, error, invalid times, save failed,
/// saved (the transient report of a save), trimming (the handles moved),
/// nap trim (a nap left alone) and trim bar (a night left alone). A save
/// failure outranks trimming because OpenPencil 05 keeps the moved handles. Invalid
/// times outrank a save failure because an invalid pair is never sent.
class AdjustSleepController extends GetxController {
  AdjustSleepController({
    required this.sleepId,
    required SleepService sleep,
    required NotesService notes,
    required MetricSeriesService series,
  }) : _sleep = sleep,
       _notes = notes,
       _series = series;

  /// The hand note slot of the nap frame.
  static const String noteSlot = 'sleep.adjust-sleep.02-nap-trim';

  /// How far the axis runs past the strap's times at either end, in minutes.
  static const int axisPadMin = 120;

  /// The minutes one tap on a stepper button, or one snap of a drag, moves a
  /// handle.
  static const int stepMin = 5;

  /// The session the route named; null when the route carried no id.
  final String? sleepId;

  final SleepService _sleep;
  final NotesService _notes;
  final MetricSeriesService _series;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<SleepTimes> times = Rxn<SleepTimes>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The bed handle, in minutes on the axis.
  final RxInt startDraftMin = 0.obs;

  /// The wake handle, in minutes on the axis. It reads past 1440 once the
  /// handle crosses midnight.
  final RxInt endDraftMin = 0.obs;

  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<ApiException> saveError = Rxn<ApiException>();
  final RxBool saved = false.obs;
  final RxnInt savedScore = RxnInt();

  /// The period's heart rate inside the axis, oldest first; empty when the
  /// read failed or the strap served none.
  final RxList<HeartRateSample> heartRate = <HeartRateSample>[].obs;

  /// The IST midnight the axis starts from.
  DateTime? _axisOrigin;

  /// The strap's own handles, in minutes on the axis.
  int? _strapStartMin;
  int? _strapEndMin;

  /// The handles the server serves now, in minutes on the axis. They differ
  /// from the strap's on a trimmed night.
  int? _servedStartMin;
  int? _servedEndMin;

  /// Guards a read or save whose answer arrived after a newer one started.
  int _fetchSeq = 0;
  int _saveSeq = 0;
  int _hrSeq = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the session and then the hand note for its day.
  Future<void> load() async {
    final seq = ++_fetchSeq;

    // A fresh read outdates whatever a save is about to answer.
    _saveSeq++;
    _hrSeq++;
    status.value = LoadStatus.loading;
    times.value = null;
    dayNotes.value = null;
    heartRate.clear();
    saving.value = false;
    _clearSaveReport();

    final id = sleepId;
    if (id == null || id.isEmpty) {
      status.value = LoadStatus.failed;
      return;
    }
    try {
      final session = await _sleep.fetchTimes(id);
      if (seq != _fetchSeq) return;
      if (!_applyTimes(session)) {
        if (seq != _fetchSeq) return;
        AppLogger.instance.log(
          'Sleep times have no start or end',
          tag: 'sleep_edit',
        );
        status.value = LoadStatus.failed;
        return;
      }
      times.value = session;
      status.value = LoadStatus.ready;
    } on ApiException {
      if (seq != _fetchSeq) return;
      status.value = LoadStatus.failed;
      return;
    } catch (error) {
      if (seq != _fetchSeq) return;
      AppLogger.instance.log(
        'Sleep times failed',
        tag: 'sleep_edit',
        error: error,
      );
      status.value = LoadStatus.failed;
      return;
    }
    await Future.wait([_readNotes(times.value?.dayKey, seq), _readHeartRate()]);
  }

  /// The state of the page, in the priority order above.
  AdjustSleepPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return AdjustSleepPageState.loading;
      case LoadStatus.failed:
        return AdjustSleepPageState.error;
      case LoadStatus.ready:
        break;
    }
    if (invalid) return AdjustSleepPageState.invalidTimes;
    if (saveFailed.value) return AdjustSleepPageState.saveFailed;
    if (saved.value) return AdjustSleepPageState.saved;
    if (edited) return AdjustSleepPageState.trimming;
    if (nap) return AdjustSleepPageState.napTrim;
    return AdjustSleepPageState.trimBar;
  }

  /// True for a nap, so the page calls it Nap times.
  bool get nap => times.value?.nap ?? false;

  /// The day the session belongs to, for the page's date line.
  String? get dayKey => times.value?.dayKey;

  /// The score of the session as the server last sent it.
  int? get score => times.value?.score;

  /// The server's hand note for the nap frame, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The bed handle, in minutes on the axis.
  int get startMin => startDraftMin.value;

  /// The wake handle, in minutes on the axis.
  int get endMin => endDraftMin.value;

  /// The bed handle's clock time as minutes after midnight.
  int get startClockMin => startDraftMin.value % (24 * 60);

  /// The wake handle's clock time as minutes after midnight.
  int get endClockMin => endDraftMin.value % (24 * 60);

  /// The strap's bed handle, in minutes on the axis.
  int? get strapStartMin => _strapStartMin;

  /// The strap's wake handle, in minutes on the axis.
  int? get strapEndMin => _strapEndMin;

  /// Where the axis starts, so the view can place the handles.
  int? get axisStartMin {
    final start = _strapStartMin;
    return start == null ? null : start - axisPadMin;
  }

  /// Where the axis ends, so the view can place the handles.
  int? get axisEndMin {
    final end = _strapEndMin;
    return end == null ? null : end + axisPadMin;
  }

  /// The axis' left edge as an instant, for the heart rate line's scale.
  DateTime? get axisStartInstant {
    final start = axisStartMin;
    return start == null ? null : _instantOf(start);
  }

  /// The axis' right edge as an instant.
  DateTime? get axisEndInstant {
    final end = axisEndMin;
    return end == null ? null : _instantOf(end);
  }

  /// [instant] as minutes after the axis origin, for the heart rate line.
  int? minuteOnAxis(DateTime instant) =>
      _axisOrigin == null ? null : _minutesOf(instant);

  /// Joins the per-day reads and keeps the samples inside the axis, oldest
  /// first. Pure: no service is touched, so the trimming rule is tested on its
  /// own.
  static List<HeartRateSample> heartRateOnAxis(
    Iterable<List<HeartRateSample>> days, {
    required DateTime from,
    required DateTime to,
  }) => [
    for (final day in days)
      for (final sample in day)
        if (!sample.sampledAt.isBefore(from) && !sample.sampledAt.isAfter(to))
          sample,
  ];

  /// The time from the bed handle to the wake handle; null while the pair is
  /// invalid.
  int? get durationMin {
    if (invalid) return null;
    return endDraftMin.value - startDraftMin.value;
  }

  /// True while the wake handle is not after the bed handle.
  bool get invalid => endDraftMin.value <= startDraftMin.value;

  /// True when the handles still match the strap's times.
  bool get usingStrapTimes => !edited;

  /// True when the handles no longer match the strap's times.
  bool get edited {
    final start = _strapStartMin;
    final end = _strapEndMin;
    if (start == null || end == null) return false;
    return startDraftMin.value != start || endDraftMin.value != end;
  }

  /// True when the handles differ from the times the server serves now.
  bool get changedFromServed =>
      startDraftMin.value != _servedStartMin ||
      endDraftMin.value != _servedEndMin;

  /// True while leaving the page would throw away moved handles.
  bool get dirty => status.value == LoadStatus.ready && changedFromServed;

  /// Save is offered only for a valid pair inside the strap's original times
  /// that differs from the times the server serves now and has not just been
  /// saved. On a trimmed night the strap's own times differ from the served
  /// ones, so putting them back can be saved.
  bool get canSave {
    final originalStart = _strapStartMin;
    final originalEnd = _strapEndMin;
    if (originalStart == null || originalEnd == null) return false;
    return status.value == LoadStatus.ready &&
        changedFromServed &&
        !invalid &&
        startDraftMin.value >= originalStart &&
        endDraftMin.value <= originalEnd &&
        !saving.value &&
        !saved.value;
  }

  /// Moves the bed handle, clamped to the strap's original bounds. A save in
  /// flight leaves the handles where they are.
  void setStart(int minutes) {
    if (status.value != LoadStatus.ready || saving.value) return;
    startDraftMin.value = _clampToBounds(minutes);
    _clearSaveReport();
  }

  /// Moves the wake handle, clamped to the strap's original bounds. A save in
  /// flight leaves the handles where they are.
  void setEnd(int minutes) {
    if (status.value != LoadStatus.ready || saving.value) return;
    endDraftMin.value = _clampToBounds(minutes);
    _clearSaveReport();
  }

  /// Puts both hands back on the strap's times.
  void useStrapTimes() {
    final start = _strapStartMin;
    final end = _strapEndMin;
    if (start == null || end == null) return;
    startDraftMin.value = start;
    endDraftMin.value = end;
    _clearSaveReport();
  }

  /// Sends the trimmed times and shows the recomputed score. A failure keeps
  /// the handles where the user left them.
  Future<bool> save() async {
    if (!canSave) return false;
    final id = sleepId;
    if (id == null) return false;
    final seq = ++_saveSeq;
    saving.value = true;
    saveFailed.value = false;
    saveError.value = null;
    saved.value = false;
    savedScore.value = null;
    try {
      final answer = await _sleep.saveTimes(
        id,
        SleepTimesUpdate(
          start: _instantOf(startDraftMin.value),
          end: _instantOf(endDraftMin.value),
        ),
      );
      if (seq != _saveSeq) return false;
      times.value = answer;
      _applyTimes(answer);
      savedScore.value = answer.score;
      saved.value = true;
      return true;
    } on ApiException catch (error) {
      if (seq != _saveSeq) return false;
      saveFailed.value = true;
      saveError.value = error;
      AppLogger.instance.log(
        'Sleep times save failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } catch (error) {
      if (seq != _saveSeq) return false;
      saveFailed.value = true;
      AppLogger.instance.log(
        'Sleep times save failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } finally {
      if (seq == _saveSeq) saving.value = false;
    }
  }

  /// Sends the same edit again after a failure.
  Future<bool> retry() => save();

  /// Places the handles from one session, and keeps the axis on its start day.
  /// False when the session has no times to place.
  bool _applyTimes(SleepTimes session) {
    final start = session.start;
    final end = session.end;
    if (start == null || end == null) return false;
    final strapStart = session.originalStart ?? start;
    final strapEnd = session.originalEnd ?? end;
    _axisOrigin = _istMidnight(strapStart.isBefore(start) ? strapStart : start);
    _strapStartMin = _minutesOf(strapStart);
    _strapEndMin = _minutesOf(strapEnd);
    _servedStartMin = _minutesOf(start);
    _servedEndMin = _minutesOf(end);
    startDraftMin.value = _servedStartMin!;
    endDraftMin.value = _servedEndMin!;
    return true;
  }

  /// The IST midnight that starts [instant]'s wall-clock day.
  DateTime _istMidnight(DateTime instant) {
    final wall = istWallClock(instant);
    return DateTime.utc(wall.year, wall.month, wall.day);
  }

  /// [instant] as minutes after the axis origin.
  int _minutesOf(DateTime instant) =>
      istWallClock(instant).difference(_axisOrigin!).inMinutes;

  /// The UTC instant of [minutes] on the axis.
  DateTime _instantOf(int minutes) => _axisOrigin!
      .add(Duration(minutes: minutes))
      .subtract(const Duration(seconds: istOffsetSec));

  int _clampToBounds(int minutes) {
    final start = _strapStartMin;
    final end = _strapEndMin;
    if (start == null || end == null) return minutes;
    return minutes.clamp(start, end);
  }

  void _clearSaveReport() {
    if (saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    savedScore.value = null;
  }

  /// Reads the strap heart rate for every IST day the axis spans and keeps the
  /// part inside it. A failure leaves the line empty and never fails the page.
  Future<void> _readHeartRate() async {
    final from = axisStartInstant;
    final to = axisEndInstant;
    final keys = _axisDayKeys();
    final seq = ++_hrSeq;
    if (from == null || to == null || keys.isEmpty) return;
    try {
      final days = await Future.wait([
        for (final key in keys) _series.fetchHeartRateForDay(key),
      ]);
      if (seq != _hrSeq) return;
      heartRate.assignAll(heartRateOnAxis(days, from: from, to: to));
    } catch (error) {
      if (seq != _hrSeq) return;
      heartRate.clear();
      AppLogger.instance.log(
        'Sleep times heart rate failed',
        tag: 'sleep_edit',
        error: error,
      );
    }
  }

  /// The IST day keys the axis spans, oldest first; two for most nights.
  List<String> _axisDayKeys() {
    final from = axisStartInstant;
    final to = axisEndInstant;
    if (from == null || to == null) return const [];
    final keys = <String>[];
    var day = dayKeyToDate(dayKeyFor(istWallClock(from)));
    final last = dayKeyToDate(dayKeyFor(istWallClock(to)));
    while (!day.isAfter(last)) {
      keys.add(dayKeyFor(day));
      day = day.add(const Duration(days: 1));
    }
    return keys;
  }

  /// Reads the day's hand note; a failure leaves the line out.
  Future<void> _readNotes(String? dayKey, int seq) async {
    if (dayKey == null) return;
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (seq != _fetchSeq) return;
      dayNotes.value = notes;
    } catch (error) {
      if (seq != _fetchSeq) return;
      AppLogger.instance.log(
        'Sleep times notes failed',
        tag: 'sleep_edit',
        error: error,
      );
    }
  }
}
