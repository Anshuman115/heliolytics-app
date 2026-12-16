import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';

/// The wake buzz states OpenPencil draws, in priority order.
enum WakeBuzzPageState {
  /// The plan read has not answered yet.
  loading,

  /// The plan read failed and the alarm follows the plan.
  failed,

  /// The alarm is off.
  off,

  /// The alarm is on, but the strap is not reachable, so it is not on the
  /// strap.
  strapLost,

  /// The alarm is on and the strap holds it.
  on,
}

/// Sleep › Wake buzz: the alarm choice kept on the phone, the plan it follows
/// and whether the strap holds it.
///
/// The page state priority is: loading, failed (only while the alarm follows
/// the plan, because the time then comes from it), off, strap lost (the alarm
/// is on but the strap is not connected or does not hold it), on.
class WakeBuzzController extends GetxController {
  WakeBuzzController({
    required SleepService sleep,
    required NotesService notes,
    required WakeBuzzStorage settings,
    required BandSessionService band,
    String Function()? today,
  }) : _sleep = sleep,
       _notes = notes,
       _settings = settings,
       _band = band,
       _today = today ?? todayDayKey;

  /// The row's hand note slot.
  static const String noteSlot = 'sleep.wake-buzz';

  final SleepService _sleep;
  final NotesService _notes;
  final WakeBuzzStorage _settings;
  final BandSessionService _band;
  final String Function() _today;

  /// The plan whose wake times the alarm follows.
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();

  /// The strap alarm capability; null until it reads.
  final Rxn<StrapWakeAlarm> alarm = Rxn<StrapWakeAlarm>();

  /// The plan read's own state; the page draws no frame for it.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The day the page is reading; a load that started on another day
  /// publishes nothing.
  final RxString dayKey = ''.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the plan, the strap alarm and the hand note in parallel. Only the
  /// plan read decides the page state while the alarm follows it; the other
  /// two log a failure and leave their values null.
  Future<void> load() async {
    final day = _today();
    dayKey.value = day;
    status.value = LoadStatus.loading;
    final notesFuture = _readNotes(day);
    final alarmFuture = _readAlarm();
    try {
      final read = await _sleep.fetchPlan();
      if (day != dayKey.value) return;
      plan.value = read;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (day != dayKey.value) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (error) {
      if (day != dayKey.value) return;
      AppLogger.instance.log(
        'Wake buzz plan failed',
        tag: 'wake_buzz',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
    if (day != dayKey.value) return;
    await Future.wait([notesFuture, alarmFuture]);
  }

  void retry() => unawaited(load());

  /// The page state OpenPencil names.
  WakeBuzzPageState get pageState {
    if (followPlan.value) {
      switch (status.value) {
        case LoadStatus.loading:
          return WakeBuzzPageState.loading;
        case LoadStatus.failed:
        case LoadStatus.notConfigured:
          return WakeBuzzPageState.failed;
        case LoadStatus.ready:
          break;
      }
    }
    if (!enabled.value) return WakeBuzzPageState.off;
    if (strapLost) return WakeBuzzPageState.strapLost;
    return WakeBuzzPageState.on;
  }

  RxBool get enabled => _settings.enabled;

  RxBool get followPlan => _settings.followPlan;

  Rx<WakeBuzzPattern> get pattern => _settings.pattern;

  /// The pattern's on and off steps in milliseconds, as the row draws them.
  List<int> get patternBars => _settings.pattern.value.barMs;

  /// The buzz time: the plan's wake for today's day type while following the
  /// plan, else the stored time.
  String? get time => followPlan.value ? planWake : _settings.time.value;

  /// The stored time, shown while the alarm does not follow the plan.
  String get storedTime => _settings.time.value;

  /// Editing the time waits while the alarm follows the plan.
  bool get canEditTime => !followPlan.value;

  /// The plan's wake time for today's day type.
  String? get planWake {
    final value = plan.value;
    if (value == null) return null;
    final weekday = dayKeyToDate(
      dayKey.value.isEmpty ? _today() : dayKey.value,
    ).weekday;
    final weekend = weekday == DateTime.saturday || weekday == DateTime.sunday;
    return weekend ? value.wakeWeekend : value.wakeWeekday;
  }

  /// The days the alarm repeats, Monday first, seven entries.
  List<bool> get days {
    final mask = followPlan.value
        ? plan.value?.daysMask
        : _settings.daysMask.value;
    return [
      for (var index = 0; index < WakeBuzzStorage.dayCount; index++)
        mask != null && mask.length == WakeBuzzStorage.dayCount
            ? mask[index] == '1'
            : false,
    ];
  }

  /// How many days of the week the alarm repeats.
  int get repeatDays => days.where((day) => day).length;

  /// True when the alarm repeats on every day.
  bool get everyDay => repeatDays == WakeBuzzStorage.dayCount;

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// Whether the strap holds the alarm; true until the capability says else.
  bool get onStrap => alarm.value?.onStrap ?? true;

  /// The alarm is on but the strap does not hold it.
  bool get strapLost => !strapConnected || !onStrap;

  /// The server's hand note for this row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  Future<void> setEnabled(bool value) => _settings.setEnabled(value);

  Future<void> setFollowPlan(bool value) => _settings.setFollowPlan(value);

  /// Stores the buzz time; it waits while the alarm follows the plan.
  Future<void> setTime(String value) async {
    if (!canEditTime) return;
    await _settings.setTime(value);
  }

  Future<void> setDaysMask(String value) async {
    if (followPlan.value) return;
    await _settings.setDaysMask(value);
  }

  /// Drops the alarm: the strap write waits for ticket 142, so the phone
  /// choice is what changes.
  Future<void> removeAlarm() => _settings.setEnabled(false);

  /// Asks the strap to connect again, for the retry button on the strap lost
  /// state. A failure is logged and leaves the state as it was.
  Future<void> retryStrap() async {
    try {
      final lease = await _band.open(BandSessionOp.strapConfig);
      lease.release();
    } catch (error) {
      AppLogger.instance.log(
        'Wake buzz strap retry failed',
        tag: 'wake_buzz',
        error: error,
      );
    }
  }

  Future<void> _readAlarm() async {
    try {
      alarm.value = await _sleep.fetchWakeAlarm();
    } catch (error) {
      AppLogger.instance.log(
        'Wake buzz alarm read failed',
        tag: 'wake_buzz',
        error: error,
      );
    }
  }

  Future<void> _readNotes(String day) async {
    try {
      final notes = await _notes.fetchDay(day);
      if (day == dayKey.value) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Wake buzz notes failed',
        tag: 'wake_buzz',
        error: error,
      );
    }
  }
}
