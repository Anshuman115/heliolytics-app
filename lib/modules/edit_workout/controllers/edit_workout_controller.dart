import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_suggestion.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_copy.dart';

/// The eight Edit workout states OpenPencil draws, in the order the page picks
/// them.
enum EditWorkoutPageState {
  trim,
  trimDragging,
  add,
  suggested,
  deleteConfirm,
  saved,
  saving,
  saveFailed,
}

/// Which handle a trim drag moves.
enum EditWorkoutHandle { start, end }

enum _FailedAction { save, delete, keep, dismiss }

/// One heart-rate bar on the trim bar, placed in one of the 39 slots.
class EditWorkoutBar {
  const EditWorkoutBar({
    required this.slot,
    required this.height,
    required this.zone,
  });

  final int slot;

  /// The bar's drawn height in pixels, between 16 and 69.
  final double height;

  /// Its zone 1 to 5, for the fill colour.
  final int zone;
}

/// Workouts › Edit workout: trim, add, suggested, delete confirm, saving,
/// save failed and saved undo, over the page it was opened from.
class EditWorkoutController extends GetxController {
  EditWorkoutController({
    required EditWorkoutRequest request,
    required ActivitiesService activities,
    MetricSeriesService? series,
    HrZonesService? hrZones,
    WorkoutRecorderService? recorder,
    DateTime Function()? now,
  }) : _request = request,
       _activities = activities,
       _series = series,
       _hrZones = hrZones,
       _recorder = recorder,
       _now = now ?? DateTime.now {
    _applyRequest();
  }

  /// The 39 heart-rate bars OpenPencil draws across the trim bar.
  static const int barSlots = 39;

  /// One minute is the smallest span a trim can keep.
  static const Duration _minimumSpan = Duration(minutes: 1);

  /// The default add span, matching the design's 34 minute draft.
  static const Duration _defaultAddSpan = Duration(minutes: 34);

  final EditWorkoutRequest _request;
  final ActivitiesService _activities;
  final MetricSeriesService? _series;
  final HrZonesService? _hrZones;
  final WorkoutRecorderService? _recorder;
  final DateTime Function() _now;

  final Rxn<DateTime> start = Rxn<DateTime>();
  final Rxn<DateTime> end = Rxn<DateTime>();
  final Rxn<DateTime> recordedStart = Rxn<DateTime>();
  final Rxn<DateTime> recordedEnd = Rxn<DateTime>();
  final Rxn<DateTime> axisStart = Rxn<DateTime>();
  final Rxn<DateTime> axisEnd = Rxn<DateTime>();
  final RxList<HeartRateSample> samples = <HeartRateSample>[].obs;
  final Rxn<EditWorkoutHandle> dragging = Rxn<EditWorkoutHandle>();
  final Rxn<WorkoutSuggestion> suggestion = Rxn<WorkoutSuggestion>();

  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<ApiException> saveError = Rxn<ApiException>();
  final RxBool saved = false.obs;
  final RxnString savedMessage = RxnString();
  final RxBool deleted = false.obs;
  final RxString dayKey = ''.obs;
  final RxString sportId = ''.obs;

  /// True while a trim Undo is being sent, and after one failed.
  final RxBool undoing = false.obs;
  final RxBool undoFailed = false.obs;

  DateTime? _previousStart;
  DateTime? _previousEnd;
  _FailedAction? _failedAction;

  EditWorkoutMode get mode => _request.mode;

  String? get activityId => _request.activityId;

  /// Today's IST day key on the controller's clock, the last day the add
  /// sheet's day picker may choose.
  String get todayKey => todayDayKey(now: _now());

  EditWorkoutPageState get pageState {
    if (saving.value) return EditWorkoutPageState.saving;
    if (saveFailed.value) return EditWorkoutPageState.saveFailed;
    if (saved.value) return EditWorkoutPageState.saved;
    switch (mode) {
      case EditWorkoutMode.trim:
        return dragging.value == null
            ? EditWorkoutPageState.trim
            : EditWorkoutPageState.trimDragging;
      case EditWorkoutMode.add:
        return EditWorkoutPageState.add;
      case EditWorkoutMode.suggested:
        return EditWorkoutPageState.suggested;
      case EditWorkoutMode.delete:
        return EditWorkoutPageState.deleteConfirm;
    }
  }

  /// True while the handles may move.
  bool get editable =>
      !saving.value &&
      !saved.value &&
      switch (mode) {
        EditWorkoutMode.trim || EditWorkoutMode.add => true,
        EditWorkoutMode.suggested || EditWorkoutMode.delete => false,
      };

  /// True while the saved toast offers Undo for a trim.
  bool get canUndo =>
      saved.value &&
      !undoing.value &&
      switch (mode) {
        EditWorkoutMode.trim => true,
        EditWorkoutMode.add ||
        EditWorkoutMode.suggested ||
        EditWorkoutMode.delete => false,
      };

  /// The add sheet's day choice; shifts the draft times with the day, never
  /// into the future, and reads that day's heart rate.
  void chooseDay(String key) {
    if (mode != EditWorkoutMode.add || saving.value) return;
    final current = dayKey.value.isEmpty ? todayKey : dayKey.value;
    if (key == current) return;
    final delta = dayKeyToDate(key).difference(dayKeyToDate(current));
    dayKey.value = key;
    final from = start.value?.add(delta);
    final to = end.value?.add(delta);
    if (from != null && to != null) {
      final latest = _latest;
      if (to.isAfter(latest)) {
        // Keeps the length, ending now.
        end.value = latest;
        start.value = _laterOf(
          latest.subtract(to.difference(from)),
          _dayStart(key),
        );
        _frameAxis(start.value!, latest);
      } else {
        start.value = from;
        end.value = to;
        axisStart.value = axisStart.value?.add(delta);
        axisEnd.value = axisEnd.value?.add(delta);
      }
    }
    samples.clear();
    unawaited(loadSamples());
  }

  /// The add sheet's time picker: puts one end of the workout at [hour]:
  /// [minute] of the chosen day, never later than now, and moves the other end
  /// with it when they would cross.
  void setTime(
    EditWorkoutHandle handle, {
    required int hour,
    required int minute,
  }) {
    if (mode != EditWorkoutMode.add || saving.value) return;
    var from = start.value;
    var to = end.value;
    if (from == null || to == null) return;
    final day = _dayStart(dayKey.value);
    final latest = _latest;
    final span = to.difference(from);
    var at = day.add(Duration(hours: hour, minutes: minute));
    if (at.isAfter(latest)) at = latest;
    if (handle == EditWorkoutHandle.start) {
      from = at;
      if (!to.isAfter(from)) to = _earlierOf(from.add(span), latest);
      if (!to.isAfter(from)) from = to.subtract(_minimumSpan);
    } else {
      to = at;
      if (!from.isBefore(to)) from = _laterOf(to.subtract(span), day);
      if (!to.isAfter(from)) to = from.add(_minimumSpan);
    }
    start.value = from;
    end.value = to;
    _frameAxis(from, to);
  }

  /// The add sheet's sport choice from the phone catalog.
  void chooseSport(String id) {
    if (mode != EditWorkoutMode.add || saving.value) return;
    if (sportById(id) == null) return;
    sportId.value = id;
  }

  bool get isRejected {
    final status = saveError.value?.statusCode;
    return status != null && status >= 400 && status < 500;
  }

  /// The failed banner offers Retry for a 5xx or a lost connection; a 4xx
  /// shows the server message and keeps the draft.
  bool get canRetry => !isRejected;

  String get failureLine {
    final message = saveError.value?.message;
    if (message != null && message.isNotEmpty) return message;
    if (isLocalDiscard && _failedAction == _FailedAction.delete) {
      return EditWorkoutCopy.discardFailed;
    }
    return EditWorkoutCopy.cloudDidNotAnswer;
  }

  /// The failed banner's title: a failed dismiss or local discard names its
  /// own action instead of the cloud save.
  String get failureTitle {
    if (_failedAction == _FailedAction.dismiss) {
      return EditWorkoutCopy.couldNotDismiss;
    }
    if (_failedAction == _FailedAction.delete && isLocalDiscard) {
      return EditWorkoutCopy.couldNotDiscard;
    }
    return EditWorkoutCopy.couldNotSave;
  }

  /// True while a failed suggested dismissal should offer Retry rather than
  /// Save again.
  bool get retryingDismiss =>
      saveFailed.value && _failedAction == _FailedAction.dismiss;

  /// True while the confirm discards the phone's copy instead of deleting the
  /// server's workout.
  bool get isLocalDiscard => _request.localClientId != null;

  /// The sport the add sheet shows.
  Sport? get sport {
    final id = sportId.value;
    if (id.isEmpty) return null;
    return sportById(id);
  }

  /// The sport label the suggestion chip shows.
  String get sportLabel {
    if (mode == EditWorkoutMode.suggested) {
      final served = suggestion.value;
      final name = served?.sportName;
      if (name != null && name.isNotEmpty) return name;
      final id = served?.sportId;
      if (id != null && id.isNotEmpty) {
        return sportById(id)?.name ?? EditWorkoutCopy.workoutWord;
      }
      return EditWorkoutCopy.workoutWord;
    }
    return sport?.name ?? EditWorkoutCopy.workoutWord;
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(loadSamples());
  }

  /// Reads the day's heart-rate samples when the caller did not pass them.
  Future<void> loadSamples() async {
    if (mode == EditWorkoutMode.delete ||
        samples.isNotEmpty ||
        _series == null) {
      return;
    }
    final key = _samplesDayKey();
    if (key == null) return;
    try {
      final all = await _series.fetchHeartRateForDay(key);
      // The day may have changed while this one was read.
      if (key == _samplesDayKey()) samples.assignAll(all);
    } catch (error) {
      AppLogger.instance.log(
        'Edit workout heart rate failed',
        tag: 'edit_workout',
        error: error,
      );
    }
  }

  /// The draft's duration, in whole minutes, rounded to the nearest minute.
  int get draftDurationMin {
    final from = start.value;
    final to = end.value;
    if (from == null || to == null) return 0;
    return (to.difference(from).inSeconds / 60).round();
  }

  /// The suggestion's duration, in whole minutes.
  int get suggestionDurationMin {
    final served = suggestion.value;
    if (served == null) return 0;
    return (served.durationSec / 60).round();
  }

  /// The draft's average heart rate from the samples inside its span.
  int? get draftAvgBpm => _avgBpm(start.value, end.value);

  /// The suggestion's average heart rate from the samples inside its span.
  int? get suggestionAvgBpm => _avgBpm(start.value, end.value);

  /// The dragged handle's nearest heart rate sample.
  int? get activeBpm {
    final handle = dragging.value;
    if (handle == null) return null;
    final at = handle == EditWorkoutHandle.start ? start.value : end.value;
    if (at == null) return null;
    return _nearestBpm(at);
  }

  /// The dragged handle's heart-rate zone, 1 to 5.
  int? get activeZone {
    final bpm = activeBpm;
    if (bpm == null) return null;
    return _zoneOf(bpm);
  }

  /// The heart-rate bars across the current axis. Samples outside it do not
  /// draw; empty buckets leave their slot blank.
  List<EditWorkoutBar> get bars {
    final from = axisStart.value;
    final to = axisEnd.value;
    if (from == null || to == null || !to.isAfter(from)) return const [];
    final spanMs = to.difference(from).inMilliseconds;
    if (spanMs <= 0) return const [];
    final sums = List<int>.filled(barSlots, 0);
    final counts = List<int>.filled(barSlots, 0);
    for (final sample in samples) {
      final at = sample.sampledAt.toUtc();
      if (at.isBefore(from) || at.isAfter(to)) continue;
      var slot = ((at.difference(from).inMilliseconds / spanMs) * barSlots)
          .floor();
      if (slot >= barSlots) slot = barSlots - 1;
      sums[slot] += sample.bpm;
      counts[slot]++;
    }
    final averages = <int?>[
      for (var i = 0; i < barSlots; i++)
        counts[i] == 0 ? null : (sums[i] / counts[i]).round(),
    ];
    final values = averages.whereType<int>().toList();
    if (values.isEmpty) return const [];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final range = high - low;
    final base = mode == EditWorkoutMode.add ? 16.0 : 42.0;
    const top = 69.0;
    return <EditWorkoutBar>[
      for (var i = 0; i < barSlots; i++)
        if (averages[i] case final bpm?)
          EditWorkoutBar(
            slot: i,
            height: range == 0
                ? (base + top) / 2
                : base + (top - base) * ((bpm - low) / range),
            zone: _zoneOf(bpm),
          ),
    ];
  }

  /// Starts showing the active handle's bubble and scrub readout.
  void beginDrag(EditWorkoutHandle handle) {
    if (!editable) return;
    dragging.value = handle;
  }

  /// Ends a handle drag.
  void endDrag() {
    dragging.value = null;
  }

  /// Moves the start handle to [next], clamped inside the axis and before the
  /// end handle.
  void setStart(DateTime next) => _placeStart(next.toUtc());

  /// Moves the end handle to [next], clamped inside the axis and after the
  /// start handle.
  void setEnd(DateTime next) => _placeEnd(next.toUtc());

  /// Where [handle] lands when it moves by [step]; null when it cannot move
  /// that way.
  DateTime? nudged(EditWorkoutHandle handle, Duration step) {
    final isStart = handle == EditWorkoutHandle.start;
    final at = isStart ? start.value : end.value;
    if (at == null) return null;
    final next = isStart ? _startFor(at.add(step)) : _endFor(at.add(step));
    return next == at ? null : next;
  }

  /// Moves [handle] by [step], under the same limits as a drag.
  void nudge(EditWorkoutHandle handle, Duration step) {
    final next = nudged(handle, step);
    if (next == null) return;
    (handle == EditWorkoutHandle.start ? start : end).value = next;
  }

  /// Saves a trim with PATCH, or an added workout with POST.
  Future<bool> save() async {
    if (mode != EditWorkoutMode.trim && mode != EditWorkoutMode.add) {
      return false;
    }
    if (saving.value) return false;
    final from = start.value;
    final to = end.value;
    if (from == null || to == null || !to.isAfter(from)) return false;
    final id = activityId;
    if (mode == EditWorkoutMode.trim && id == null) return false;
    _begin();
    try {
      if (mode == EditWorkoutMode.trim) {
        await _activities.updateActivityTimes(id!, start: from, end: to);
        savedMessage.value = EditWorkoutCopy.trimmedToast(from);
      } else {
        await _activities.createActivity(
          dayKey: dayKey.value,
          start: from,
          end: to,
          sportId: sportId.value,
        );
        savedMessage.value = EditWorkoutCopy.addedToast;
      }
      saved.value = true;
      _reportChanged();
      return true;
    } catch (error) {
      _fail(error, _FailedAction.save);
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Deletes the recorded workout after the confirm dialog.
  Future<bool> deleteWorkout() async {
    if (mode != EditWorkoutMode.delete || saving.value) return false;
    final localClientId = _request.localClientId;
    if (localClientId != null) {
      final recorder = _recorder;
      if (recorder == null) return false;
      _begin();
      try {
        await recorder.discard(localClientId);
        deleted.value = true;
        _reportChanged();
        close();
        return true;
      } catch (error) {
        _fail(error, _FailedAction.delete);
        return false;
      } finally {
        saving.value = false;
      }
    }
    final id = activityId;
    if (id == null) return false;
    _begin();
    try {
      await _activities.deleteActivity(id);
      deleted.value = true;
      _reportChanged();
      close(
        result: EditWorkoutDeleted(id: id, dayKey: dayKey.value),
      );
      return true;
    } catch (error) {
      _fail(error, _FailedAction.delete);
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Accepts the suggested workout.
  Future<bool> keepSuggestion() async {
    if (mode != EditWorkoutMode.suggested || saving.value) return false;
    final id = suggestion.value?.id;
    if (id == null) return false;
    _begin();
    try {
      await _activities.keepActivity(id);
      savedMessage.value = EditWorkoutCopy.addedToast;
      saved.value = true;
      _reportChanged();
      return true;
    } catch (error) {
      _fail(error, _FailedAction.keep);
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Dismisses the suggested workout.
  Future<bool> dismissSuggestion() async {
    if (mode != EditWorkoutMode.suggested || saving.value) return false;
    final id = suggestion.value?.id;
    if (id == null) return false;
    _begin();
    try {
      await _activities.dismissSuggestion(id);
      _reportChanged();
      return true;
    } catch (error) {
      _fail(error, _FailedAction.dismiss);
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Sends the last failed write again. A suggested dismissal closes once it
  /// succeeds, so the sheet does not stay over the page it was opened from.
  Future<bool> retry() async {
    if (saving.value) return false;
    final wasDismiss = _failedAction == _FailedAction.dismiss;
    final ok = await switch (_failedAction) {
      _FailedAction.delete => deleteWorkout(),
      _FailedAction.keep => keepSuggestion(),
      _FailedAction.dismiss => dismissSuggestion(),
      _FailedAction.save || null => switch (mode) {
        EditWorkoutMode.suggested => keepSuggestion(),
        EditWorkoutMode.delete => deleteWorkout(),
        EditWorkoutMode.trim || EditWorkoutMode.add => save(),
      },
    };
    if (ok && wasDismiss) close();
    return ok;
  }

  /// Undoes a trim: PATCHes the served times back. A failed one may be sent
  /// again; [undoFailed] says it did not land.
  Future<bool> undo() async {
    if (!canUndo) return false;
    final id = activityId;
    if (id == null) return false;
    final from = _previousStart;
    final to = _previousEnd;
    if (from == null || to == null) return false;
    undoing.value = true;
    undoFailed.value = false;
    try {
      await _activities.updateActivityTimes(id, start: from, end: to);
      start.value = from;
      end.value = to;
      saved.value = false;
      savedMessage.value = null;
      saveFailed.value = false;
      saveError.value = null;
      _reportChanged();
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Edit workout undo failed',
        tag: 'edit_workout',
        error: error,
      );
      undoFailed.value = true;
      return false;
    } finally {
      undoing.value = false;
    }
  }

  /// Closes the route back to the page beneath, returning [result] to it.
  void close({Object? result}) {
    try {
      final navigator = Get.key.currentState;
      if (navigator != null && navigator.canPop()) navigator.pop(result);
    } catch (_) {
      // A controller test runs without a widget binding or a navigator.
    }
  }

  void _applyRequest() {
    dayKey.value = _request.dayKey ?? '';
    samples.assignAll(_request.samples);
    switch (mode) {
      case EditWorkoutMode.trim:
        final now = _now().toUtc();
        final from = _request.start?.toUtc() ?? now;
        var to = _request.end?.toUtc() ?? from.add(_defaultAddSpan);
        if (!to.isAfter(from)) to = from.add(_minimumSpan);
        var recordedFrom = _request.recordedStart?.toUtc() ?? from;
        var recordedTo = _request.recordedEnd?.toUtc() ?? to;
        if (!recordedTo.isAfter(recordedFrom)) {
          recordedFrom = from;
          recordedTo = to;
        }
        recordedStart.value = recordedFrom;
        recordedEnd.value = recordedTo;
        axisStart.value = recordedFrom;
        axisEnd.value = recordedTo;
        final initialStart = _clampStart(from, recordedFrom, recordedTo);
        final initialEnd = _clampEnd(to, initialStart, recordedTo);
        start.value = initialStart;
        end.value = initialEnd;
        _previousStart = initialStart;
        _previousEnd = initialEnd;
      case EditWorkoutMode.add:
        final key = _request.dayKey ?? todayDayKey(now: _now());
        dayKey.value = key;
        sportId.value = _request.sportId ?? 'free_training';
        final now = _now().toUtc();
        final draftEnd =
            _request.end?.toUtc() ?? _floorTo(now, const Duration(minutes: 5));
        var draftStart =
            _request.start?.toUtc() ??
            _laterOf(draftEnd.subtract(_defaultAddSpan), _dayStart(key));
        var endAt = draftEnd;
        if (!endAt.isAfter(draftStart)) endAt = draftStart.add(_minimumSpan);
        _frameAxis(draftStart, endAt);
        draftStart = _clampStart(draftStart, axisStart.value!, axisEnd.value!);
        start.value = draftStart;
        end.value = _clampEnd(endAt, draftStart, axisEnd.value!);
      case EditWorkoutMode.suggested:
        final served = _request.suggestion;
        if (served != null) {
          suggestion.value = served;
          final from = served.start.toUtc();
          var to = served.end.toUtc();
          if (!to.isAfter(from)) to = from.add(_minimumSpan);
          axisStart.value = from;
          axisEnd.value = to;
          start.value = from;
          end.value = to;
          dayKey.value = _request.dayKey ?? dayKeyFor(istWallClock(from));
          sportId.value = served.sportId ?? '';
        }
      case EditWorkoutMode.delete:
        break;
    }
  }

  void _placeStart(DateTime next) {
    final value = _startFor(next);
    if (value != null) start.value = value;
  }

  void _placeEnd(DateTime next) {
    final value = _endFor(next);
    if (value != null) end.value = value;
  }

  /// Where the start may go for [next]; null when it may not move at all.
  DateTime? _startFor(DateTime next) {
    if (!editable) return null;
    final endAt = end.value;
    final from = axisStart.value;
    if (endAt == null || from == null) return null;
    final latest = endAt.subtract(_minimumSpan);
    if (latest.isBefore(from)) return null;
    return next.isBefore(from) ? from : (next.isAfter(latest) ? latest : next);
  }

  /// Where the end may go for [next]; null when it may not move at all.
  DateTime? _endFor(DateTime next) {
    if (!editable) return null;
    final startAt = start.value;
    var to = axisEnd.value;
    if (startAt == null || to == null) return null;
    // An added workout cannot end later than now.
    if (mode == EditWorkoutMode.add) to = _earlierOf(to, _latest);
    final earliest = startAt.add(_minimumSpan);
    if (earliest.isAfter(to)) return null;
    return next.isBefore(earliest)
        ? earliest
        : (next.isAfter(to) ? to : next);
  }

  /// Now, to the whole minute: the latest an added workout may reach.
  DateTime get _latest => _floorTo(_now(), const Duration(minutes: 1));

  /// Midnight IST at the start of [key].
  static DateTime _dayStart(String key) =>
      dayKeyToDate(key).subtract(const Duration(seconds: istOffsetSec));

  static DateTime _earlierOf(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

  static DateTime _laterOf(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  /// The add bar's window around [from]–[to]: from the hour before the start,
  /// four hours unless the workout runs longer, inside the chosen day.
  void _frameAxis(DateTime from, DateTime to) {
    final day = _dayStart(dayKey.value);
    final axisFrom = _laterOf(
      _floorToIstHour(from).subtract(const Duration(hours: 1)),
      _earlierOf(day, from),
    );
    var axisTo = axisFrom.add(const Duration(hours: 4));
    if (to.isAfter(axisTo)) {
      axisTo = _floorToIstHour(to).add(const Duration(hours: 2));
    }
    axisStart.value = axisFrom;
    axisEnd.value = axisTo;
  }

  static DateTime _clampStart(DateTime value, DateTime from, DateTime to) {
    final latest = to.subtract(_minimumSpan);
    if (latest.isBefore(from)) return from;
    if (value.isBefore(from)) return from;
    if (value.isAfter(latest)) return latest;
    return value;
  }

  static DateTime _clampEnd(DateTime value, DateTime from, DateTime to) {
    final earliest = from.add(_minimumSpan);
    if (earliest.isAfter(to)) return to;
    if (value.isBefore(earliest)) return earliest;
    if (value.isAfter(to)) return to;
    return value;
  }

  /// Floors [value] to the whole IST hour, so the add axis labels land on the
  /// clock hours OpenPencil draws (11:00, 13:00, 15:00).
  static DateTime _floorToIstHour(DateTime value) {
    const offset = Duration(seconds: istOffsetSec);
    final wall = value.toUtc().add(offset);
    final hour = DateTime.utc(wall.year, wall.month, wall.day, wall.hour);
    return hour.subtract(offset);
  }

  /// Floors [value] to the multiple of [step] since the UTC day's start.
  static DateTime _floorTo(DateTime value, Duration step) {
    final utc = value.toUtc();
    final day = DateTime.utc(utc.year, utc.month, utc.day);
    final ms = utc.difference(day).inMilliseconds;
    final stepMs = step.inMilliseconds;
    if (stepMs <= 0) return utc;
    return day.add(Duration(milliseconds: ms ~/ stepMs * stepMs));
  }

  String? _samplesDayKey() {
    final key = dayKey.value;
    if (key.isNotEmpty) return key;
    final served = suggestion.value;
    if (served == null) return null;
    return dayKeyFor(istWallClock(served.start));
  }

  int? _avgBpm(DateTime? from, DateTime? to) {
    if (from == null || to == null) return null;
    var sum = 0;
    var count = 0;
    for (final sample in samples) {
      final at = sample.sampledAt.toUtc();
      if (at.isBefore(from) || at.isAfter(to)) continue;
      sum += sample.bpm;
      count++;
    }
    if (count == 0) return null;
    return (sum / count).round();
  }

  int? _nearestBpm(DateTime at) {
    final from = axisStart.value;
    final to = axisEnd.value;
    if (from == null || to == null) return null;
    HeartRateSample? nearest;
    var bestGap = 0;
    for (final sample in samples) {
      final sampleAt = sample.sampledAt.toUtc();
      if (sampleAt.isBefore(from) || sampleAt.isAfter(to)) continue;
      final gap = (sampleAt.difference(at)).inMilliseconds.abs();
      if (nearest == null || gap < bestGap) {
        nearest = sample;
        bestGap = gap;
      }
    }
    return nearest?.bpm;
  }

  int _zoneOf(int bpm) {
    final model =
        _hrZones?.current.value?.model ??
        const HrZoneModel(maxHr: defaultMaxHrFallback);
    return model.zoneOf(bpm) ?? 1;
  }

  void _begin() {
    saving.value = true;
    saveFailed.value = false;
    saveError.value = null;
    saved.value = false;
    savedMessage.value = null;
  }

  void _fail(Object error, _FailedAction action) {
    _failedAction = action;
    saveFailed.value = true;
    saveError.value = error is ApiException ? error : null;
    AppLogger.instance.log(
      'Edit workout ${action.name} failed',
      tag: 'edit_workout',
      error: error,
    );
  }

  void _reportChanged() {
    final key = dayKey.value;
    if (key.isNotEmpty) _activities.markChanged(key);
  }
}
