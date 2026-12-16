import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/relative_time.dart';
import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';

/// The Alarms states OpenPencil draws, in manifest order.
enum StrapAlarmsPageState {
  list,
  addOrEdit,
  allOff,
  deleteAllConfirm,
  saved,
  reading,
  readFailed,
  strapOffline,
  saving,
  saveFailed,
  empty,
}

/// Strap alarms: the alarm slots, the strap's wake alarm report, the alarm
/// choice kept on the phone, and the connection state the page draws.
///
/// The strap alarm slots come from [StrapAlarmService], which reads the
/// `strap-alarms` capability fixture until ticket 142 builds the protocol.
/// The first slot is the wake buzz: its time, days and switch are the ones
/// [WakeBuzzStorage] keeps, so its rules are not repeated here.
class StrapAlarmsController extends GetxController {
  StrapAlarmsController({
    required SleepService sleep,
    required WakeBuzzStorage settings,
    required StrapAlarmService alarms,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    DateTime Function()? now,
  }) : _sleep = sleep,
       _settings = settings,
       _alarms = alarms,
       _band = band,
       _sync = sync,
       _now = now ?? DateTime.now;

  static const String _logTag = 'alarms';

  final SleepService _sleep;
  final WakeBuzzStorage _settings;
  final StrapAlarmService _alarms;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  /// The strap wake alarm read; null until it reads.
  final Rxn<StrapWakeAlarm> alarm = Rxn<StrapWakeAlarm>();

  /// The alarm slots read; null until they read.
  final Rxn<StrapAlarmSlots> slots = Rxn<StrapAlarmSlots>();

  /// When the alarms last read, for the read age.
  final Rxn<DateTime> lastReadAt = Rxn<DateTime>();

  /// The last read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True while a write runs.
  final RxBool saving = false.obs;

  /// True when the last write failed; the values keep what they had.
  final RxBool saveFailed = false.obs;

  /// True after a write lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

  /// True while the edit sheet is open.
  final RxBool alarmSheetOpen = false.obs;

  /// The slot the edit sheet edits; null for a new alarm.
  final Rxn<String> editingSlotId = Rxn<String>();

  /// True while the delete all confirmation is open.
  final RxBool deleteAllConfirm = false.obs;

  /// True while a connect from the offline banner runs.
  final RxBool connecting = false.obs;

  int _generation = 0;
  bool _writing = false;
  Future<void> Function()? _failedWrite;
  Future<void>? _connectInFlight;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the strap wake alarm and the alarm slots. Each call is a new read;
  /// an older reply never replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    try {
      final wake = await _sleep.fetchWakeAlarm();
      final read = await _alarms.fetch();
      if (generation != _generation) return;
      alarm.value = wake;
      slots.value = read;
      lastReadAt.value = _now();
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log('Alarms read failed', tag: _logTag, error: error);
      status.value = LoadStatus.failed;
    }
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. a write is running,
  /// 2. the last write failed,
  /// 3. the delete all confirmation is open,
  /// 4. the edit sheet is open,
  /// 5. a saved toast is showing,
  /// 6. the last read failed (or the strap returned no alarm value),
  /// 7. a read is running and nothing has read yet,
  /// 8. the strap is disconnected while the last read stays on screen,
  /// 9. no alarm slot is set,
  /// 10. every slot is off,
  /// 11. at least one slot is on.
  StrapAlarmsPageState get state {
    if (saving.value) return StrapAlarmsPageState.saving;
    if (saveFailed.value) return StrapAlarmsPageState.saveFailed;
    if (deleteAllConfirm.value) return StrapAlarmsPageState.deleteAllConfirm;
    if (alarmSheetOpen.value) return StrapAlarmsPageState.addOrEdit;
    if (saved.value) return StrapAlarmsPageState.saved;
    if (status.value == LoadStatus.failed ||
        status.value == LoadStatus.notConfigured) {
      return StrapAlarmsPageState.readFailed;
    }
    final enabled = strapEnabled;
    if (enabled == null) {
      if (status.value == LoadStatus.loading) {
        return StrapAlarmsPageState.reading;
      }
      return StrapAlarmsPageState.readFailed;
    }
    if (!strapConnected) return StrapAlarmsPageState.strapOffline;
    final rows = slotRows;
    if (rows.isEmpty) return StrapAlarmsPageState.empty;
    if (rows.every((slot) => !slot.enabled)) {
      return StrapAlarmsPageState.allOff;
    }
    return StrapAlarmsPageState.list;
  }

  /// The strap's wake alarm switch; null when the strap cannot be read.
  bool? get strapEnabled => alarm.value?.enabled;

  /// Whether the strap holds the wake alarm; true until it says else.
  bool get onStrap => alarm.value?.onStrap ?? true;

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The current time from the injected clock, for the next alarm chip.
  DateTime get now => _now();

  /// The read age in the shared relative form; null before a read.
  String? get readAgo {
    final at = lastReadAt.value;
    return at == null ? null : timeAgo(at, _now());
  }

  /// The alarm choice kept on the phone.
  bool get enabled => _settings.enabled.value;

  /// The wake alarm time, local `HH:MM`.
  String get time => _settings.time.value;

  /// The wake alarm repeat days, Monday first.
  List<bool> get days {
    final mask = _settings.daysMask.value;
    return [
      for (var index = 0; index < WakeBuzzStorage.dayCount; index++)
        mask.length == WakeBuzzStorage.dayCount && mask[index] == '1',
    ];
  }

  /// The slot rows the page draws. The first slot is the wake buzz, so its
  /// time, days and switch come from [WakeBuzzStorage], not the fixture.
  List<StrapAlarmSlot> get slotRows {
    final read = slots.value?.slots ?? const <StrapAlarmSlot>[];
    if (read.isEmpty) return read;
    final first = read.first;
    return [
      first.copyWith(
        time: time,
        daysMask: _settings.daysMask.value,
        enabled: enabled,
      ),
      ...read.skip(1),
    ];
  }

  /// The id of the wake buzz slot; null before the slots read.
  String? get wakeSlotId => slots.value?.slots.firstOrNull?.id;

  /// Turns the wake alarm on or off on the phone. The strap write waits for
  /// ticket 142.
  Future<bool> setAlarmEnabled(bool value) =>
      _write(() => _settings.setEnabled(value));

  /// Stores the wake alarm time and repeat days on the phone.
  Future<bool> saveAlarm({required String time, required String daysMask}) =>
      _write(() async {
        await _settings.setTime(time);
        await _settings.setDaysMask(daysMask);
      });

  /// Turns one slot on or off. The wake slot writes the phone choice; the
  /// other slots write the alarm service.
  Future<bool> toggleSlot(StrapAlarmSlot slot) {
    if (slot.id == wakeSlotId) return setAlarmEnabled(!slot.enabled);
    return _write(() => _alarms.setSlotEnabled(slot.id, !slot.enabled));
  }

  /// Saves a slot's time and days. The wake slot writes the phone choice; the
  /// other slots write the alarm service.
  Future<bool> saveSlot({
    required String id,
    required String time,
    required String daysMask,
  }) {
    if (id == wakeSlotId) {
      return saveAlarm(time: time, daysMask: daysMask);
    }
    final current = slots.value?.slots.firstWhereOrNull(
      (slot) => slot.id == id,
    );
    if (current == null) return Future<bool>.value(false);
    return _write(
      () => _alarms.saveSlot(current.copyWith(time: time, daysMask: daysMask)),
    );
  }

  /// Removes one slot. The wake slot is turned off; the other slots leave the
  /// alarm service.
  Future<bool> deleteSlot(StrapAlarmSlot slot) {
    if (slot.id == wakeSlotId) return setAlarmEnabled(false);
    return _write(() => _alarms.deleteSlot(slot.id));
  }

  /// Removes every alarm: the wake alarm off with no repeat days, and every
  /// slot gone.
  Future<bool> deleteAllAlarms() => _write(() async {
    await _settings.setEnabled(false);
    await _settings.setDaysMask(WakeBuzzStorage.noDaysMask);
    await _alarms.deleteAll();
  });

  /// Sends the failed write again: the same values the user chose, so a retry
  /// after a partial write completes it.
  Future<bool> retrySave() async {
    final write = _failedWrite;
    if (write == null) return false;
    return _write(write);
  }

  /// Opens the edit sheet for [id], or for a new alarm when it is null.
  void openAlarm({String? id}) {
    saved.value = false;
    editingSlotId.value = id;
    alarmSheetOpen.value = true;
  }

  /// Closes the edit sheet.
  void closeAlarm() => alarmSheetOpen.value = false;

  /// Opens the delete all confirmation.
  void askDeleteAll() {
    saved.value = false;
    deleteAllConfirm.value = true;
  }

  /// Closes the delete all confirmation without deleting.
  void cancelDeleteAll() => deleteAllConfirm.value = false;

  /// Confirms the delete: closes the confirmation, then removes the alarms.
  Future<bool> confirmDeleteAll() {
    deleteAllConfirm.value = false;
    return deleteAllAlarms();
  }

  /// Hides the saved toast.
  void dismissSaved() => saved.value = false;

  /// Asks the strap to connect, then reads the alarms again. Another call
  /// while one runs returns the open one. A failure is logged and leaves the
  /// page as it was.
  Future<void> connect() {
    final open = _connectInFlight;
    if (open != null) return open;
    connecting.value = true;
    final call = _connect().whenComplete(() {
      _connectInFlight = null;
      connecting.value = false;
    });
    _connectInFlight = call;
    return call;
  }

  Future<void> _connect() async {
    try {
      await _sync.connect();
    } catch (error) {
      AppLogger.instance.log(
        'Alarms connect failed',
        tag: _logTag,
        error: error,
      );
    }
    await load();
  }

  /// Runs one write. A second call while one runs returns false at once and
  /// writes nothing. A failure keeps the values, marks [saveFailed] and
  /// remembers the write for [retrySave].
  Future<bool> _write(Future<void> Function() write) async {
    if (_writing) return false;
    _writing = true;
    saving.value = true;
    saveFailed.value = false;
    saved.value = false;
    try {
      await write();
      saved.value = true;
      _failedWrite = null;
      return true;
    } catch (error) {
      AppLogger.instance.log('Alarms save failed', tag: _logTag, error: error);
      saveFailed.value = true;
      _failedWrite = write;
      return false;
    } finally {
      saving.value = false;
      _writing = false;
    }
  }
}
