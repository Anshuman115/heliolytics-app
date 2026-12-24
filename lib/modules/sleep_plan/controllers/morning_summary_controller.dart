import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/sleep_week_nights.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/morning_summary.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';

/// The morning summary states OpenPencil draws, in priority order.
enum MorningSummaryPageState {
  loading,
  failed,

  /// The night started an hour or more after the plan, whatever the wake.
  missed,

  /// The night ran short of the plan but the user was up well before the
  /// alarm.
  wokeBeforeAlarm,

  /// The night met the sleep need.
  hitThePlan,

  /// The night ran short without a late start or an early wake. OpenPencil draws no
  /// frame for it; the note line carries it.
  aLittleShort,
}

/// Sleep › Morning summary: one night against its plan, the deltas, what the
/// strap alarm did and the last seven nights.
///
/// The page state priority is: loading, failed, missed (the bed time came 60
/// minutes or more after the plan), woke before the alarm (the wake came 10
/// minutes or more before the plan), hit the plan (the night met the sleep
/// need), a little short.
class MorningSummaryController extends GetxController {
  MorningSummaryController({
    required String dayKey,
    required SleepService sleep,
    required NotesService notes,
  }) : _sleep = sleep,
       _notes = notes,
       dayKey = dayKey.obs;

  /// The row's hand note slot.
  static const String noteSlot = 'sleep.morning-summary';

  /// How late a bed time has to be for the missed state.
  static const int lateNightMin = 60;

  /// How early the wake has to be for the woke before the alarm state.
  static const int earlyWakeMin = 10;

  /// The nights the dot row draws.
  static const int weekWindow = 7;

  final SleepService _sleep;
  final NotesService _notes;

  /// The night the page shows.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<MorningSummary> summary = Rxn<MorningSummary>();

  /// The plan whose nights the dot row draws; its own failure leaves the row
  /// empty.
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  StreamSubscription<String>? _sleepChanges;

  /// Bumped by every [load]; a read that finishes after a newer one started,
  /// even for the same day, writes nothing.
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    _sleepChanges = _sleep.changes.listen((changed) {
      if (changed != dayKey.value) return;
      unawaited(load());
    });
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_sleepChanges?.cancel());
    super.onClose();
  }

  /// Moves the page to [day] and reads it again.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    await load();
  }

  void retry() => unawaited(load());

  /// Reads the night, the plan behind the dot row and the hand note in
  /// parallel. Only the night read decides the page state.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    bool stale() => generation != _generation || key != dayKey.value;
    final notesFuture = _readNotes(stale);
    final planFuture = _readPlan(stale);
    try {
      final read = await _sleep.fetchMorningSummary(key);
      if (stale()) return;
      summary.value = read;
      status.value = LoadStatus.ready;
    } on ApiException {
      if (stale()) return;
      status.value = LoadStatus.failed;
    } catch (error) {
      if (stale()) return;
      AppLogger.instance.log(
        'Morning summary failed',
        tag: 'morning_summary',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
    if (stale()) return;
    await Future.wait([notesFuture, planFuture]);
  }

  /// The page state OpenPencil names.
  MorningSummaryPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return MorningSummaryPageState.loading;
      case LoadStatus.failed:
        return MorningSummaryPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (summary.value == null) return MorningSummaryPageState.failed;
    if ((lateMin ?? 0) >= lateNightMin) {
      return MorningSummaryPageState.missed;
    }
    if ((earlyMin ?? 0) >= earlyWakeMin) {
      return MorningSummaryPageState.wokeBeforeAlarm;
    }
    final asleep = asleepMin;
    final need = needMin;
    if (asleep != null && need != null && asleep >= need) {
      return MorningSummaryPageState.hitThePlan;
    }
    return MorningSummaryPageState.aLittleShort;
  }

  /// The planned lights-out time.
  String? get bedPlan => summary.value?.plan?.bed;

  /// The planned wake time.
  String? get wakePlan => summary.value?.plan?.wake;

  /// The sleep the plan asked for: the goal once one is set, else the need.
  int? get needMin => summary.value?.plan?.askedMin;

  /// True when the plan runs on the sleep goal and not on the need.
  bool get fromGoal {
    final plan = summary.value?.plan;
    return plan?.targetMin != null && plan?.targetMin != plan?.sleepNeedMin;
  }

  /// The clock time sleep began.
  String? get bedActual => summary.value?.actual?.bed;

  /// The clock time the user got up.
  String? get wakeActual => summary.value?.actual?.wake;

  /// Minutes asleep.
  int? get asleepMin => summary.value?.actual?.asleepMin;

  /// Minutes after the plan the night began; negative means earlier.
  int? get bedDeltaMin =>
      summary.value?.deltas?.bedMin ?? _clockDelta(bedPlan, bedActual);

  /// Minutes after the plan the night ended; negative means earlier.
  int? get wakeDeltaMin =>
      summary.value?.deltas?.wakeMin ?? _clockDelta(wakePlan, wakeActual);

  /// Minutes asleep minus the sleep need; negative means short.
  int? get asleepDeltaMin => summary.value?.asleepDeltaMin;

  /// How late the night began against the plan.
  int? get lateMin => bedDeltaMin;

  /// How early the user got up against the plan.
  int? get earlyMin {
    final delta = wakeDeltaMin;
    return delta == null ? null : -delta;
  }

  /// Minutes the night fell short of the need; negative means over.
  int? get shortfallMin {
    final delta = asleepDeltaMin;
    return delta == null ? null : -delta;
  }

  /// True when the server sent a strap alarm for the night. Strap alarms are
  /// not built yet, so the summary carries none and the buzz card stays out.
  bool get hasAlarm => summary.value?.alarm != null;

  /// When the strap alarm fired; null when it did not.
  DateTime? get alarmFiredAt => summary.value?.alarm?.firedAt;

  /// True when the alarm was skipped.
  bool get alarmSkipped => summary.value?.alarm?.skipped ?? false;

  /// When the alarm was stopped.
  DateTime? get alarmStoppedAt => summary.value?.alarm?.stoppedAt;

  /// How many taps on the strap stopped the alarm.
  int? get stopTaps => summary.value?.alarm?.stopTaps;

  /// The nights that hit the plan in a row, this night included.
  int? get streak => summary.value?.streak;

  /// The nights of the seven days ending on [dayKey], oldest first; a day
  /// without a finished night is null and draws an empty dot.
  List<SleepPlanNight?> get weekNights =>
      sleepNightsEnding(plan.value?.nights, dayKey.value, window: weekWindow);

  /// The server's hand note for this row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  /// [actual] minus [planned] on the 24 hour clock, in minutes; null when
  /// either clock time is unreadable.
  static int? _clockDelta(String? planned, String? actual) {
    final from = _minutesAfterMidnight(planned);
    final to = _minutesAfterMidnight(actual);
    if (from == null || to == null) return null;
    const day = 24 * 60;
    const halfDay = day ~/ 2;
    return ((to - from + halfDay) % day) - halfDay;
  }

  static int? _minutesAfterMidnight(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  Future<void> _readPlan(bool Function() stale) async {
    try {
      final read = await _sleep.fetchPlan();
      if (!stale()) plan.value = read;
    } catch (error) {
      AppLogger.instance.log(
        'Morning summary plan failed',
        tag: 'morning_summary',
        error: error,
      );
    }
  }

  Future<void> _readNotes(bool Function() stale) async {
    try {
      final notes = await _notes.fetchDay(dayKey.value);
      if (!stale()) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Morning summary notes failed',
        tag: 'morning_summary',
        error: error,
      );
    }
  }
}
