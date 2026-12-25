import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/utils/relative_time.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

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

/// Strap alarms: the alarms the strap holds, read and written through
/// [StrapAlarmService], and the connection state the page draws.
///
/// The strap is the only store. A read that fails before any read succeeded
/// is [StrapAlarmsPageState.readFailed], never an empty list; once a list has
/// been read, a failed refresh keeps that list on screen as the last read
/// ([StrapAlarmsPageState.strapOffline]).
class StrapAlarmsController extends GetxController {
  StrapAlarmsController({
    required StrapAlarmService alarms,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    DateTime Function()? now,
  }) : _alarms = alarms,
       _band = band,
       _sync = sync,
       _now = now ?? DateTime.now;

  static const String _logTag = 'alarms';

  /// What a new alarm starts as: 07:00, Monday to Friday, on.
  static const String draftTime = '07:00';
  static const String draftDaysMask = '1111100';

  final StrapAlarmService _alarms;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  /// The last read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// Why the last read was refused; null when the strap did not answer.
  String? readError;

  /// True while a write runs; other edits wait.
  final RxBool saving = false.obs;

  /// True when the last write failed; the list keeps what the strap said.
  final RxBool saveFailed = false.obs;

  /// Why the failed write was refused, when the strap was never asked; null
  /// when it did not answer.
  String? saveError;

  /// True after a write lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

  /// True while the edit sheet is open.
  final RxBool alarmSheetOpen = false.obs;

  /// The slot the edit sheet edits; null for a new alarm.
  final RxnInt editingIndex = RxnInt();

  /// The slot the last save wrote, for the new badge.
  final RxnInt lastSavedIndex = RxnInt();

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

  /// Reads the alarm list from the strap. Each call is a new read; an older
  /// reply never replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    try {
      await _alarms.read();
      if (generation != _generation) return;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log('Alarms read failed', tag: _logTag, error: error);
      readError = error is StrapAlarmException ? error.reason : null;
      status.value = LoadStatus.failed;
    }
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. a write is running,
  /// 2. the last write failed,
  /// 3. the delete all confirmation is open,
  /// 4. the edit sheet is open,
  /// 5. a saved toast is showing,
  /// 6. nothing has read yet: reading, or the read failed,
  /// 7. the strap is disconnected or the last refresh failed, so the last
  ///    read stays on screen,
  /// 8. the strap has no alarm,
  /// 9. every alarm is off,
  /// 10. at least one alarm is on.
  StrapAlarmsPageState get state {
    if (saving.value) return StrapAlarmsPageState.saving;
    if (saveFailed.value) return StrapAlarmsPageState.saveFailed;
    if (deleteAllConfirm.value) return StrapAlarmsPageState.deleteAllConfirm;
    if (alarmSheetOpen.value) return StrapAlarmsPageState.addOrEdit;
    if (saved.value) return StrapAlarmsPageState.saved;
    return listState;
  }

  /// What the alarm list itself is, whatever sheet, save or toast is over it.
  /// The headline draws this.
  StrapAlarmsPageState get listState {
    if (_alarms.list.value == null) {
      return status.value == LoadStatus.loading
          ? StrapAlarmsPageState.reading
          : StrapAlarmsPageState.readFailed;
    }
    if (status.value == LoadStatus.failed || !strapConnected) {
      return StrapAlarmsPageState.strapOffline;
    }
    final rows = alarms;
    if (rows.isEmpty) return StrapAlarmsPageState.empty;
    if (rows.every((alarm) => !alarm.enabled)) {
      return StrapAlarmsPageState.allOff;
    }
    return StrapAlarmsPageState.list;
  }

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The current time from the injected clock, for the next alarm chip.
  DateTime get now => _now();

  /// The alarms of the last read, sorted by time; empty before a read.
  List<StrapAlarm> get alarms =>
      _alarms.list.value?.alarms ?? const <StrapAlarm>[];

  /// The read age in the shared relative form; null before a read.
  String? get readAgo {
    final at = _alarms.list.value?.readAt;
    return at == null ? null : timeAgo(at, _now());
  }

  /// Turns one alarm on or off; only its enabled bit changes.
  Future<bool> toggleAlarm(StrapAlarm alarm) =>
      _write(() => _alarms.setEnabled(alarm.index, !alarm.enabled));

  /// Saves the sheet: a new alarm when [index] is null, else the time and
  /// days of that alarm. Days the user did not touch keep the strap's own
  /// repeat mask, such as the workday calendar.
  Future<bool> saveAlarm({
    int? index,
    required String time,
    required String daysMask,
  }) {
    final parts = time.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    if (index == null) {
      return _write(() async {
        final added = await _alarms.add(
          StrapAlarmDraft(
            hour: hour,
            minute: minute,
            repeatMask: StrapAlarm.daysToMask(daysMask),
          ),
        );
        lastSavedIndex.value = added.index;
      });
    }
    final current = alarms.firstWhereOrNull((alarm) => alarm.index == index);
    if (current == null) return Future<bool>.value(false);
    final mask = daysMask == current.daysMask
        ? current.repeatMask
        : StrapAlarm.daysToMask(daysMask);
    return _write(() async {
      await _alarms.edit(index, hour: hour, minute: minute, repeatMask: mask);
      lastSavedIndex.value = index;
    });
  }

  /// Removes one alarm from the strap.
  Future<bool> deleteAlarm(StrapAlarm alarm) =>
      _write(() => _alarms.delete(alarm.index));

  /// Removes every alarm from the strap.
  Future<bool> deleteAllAlarms() => _write(() => _alarms.deleteAll());

  /// Sends the failed write again. An add that may have landed is looked for
  /// in the list first, so a retry never adds a second alarm.
  Future<bool> retrySave() async {
    final write = _failedWrite;
    if (write == null) return false;
    return _write(write);
  }

  /// Opens the edit sheet for the alarm in slot [index], or for a new alarm
  /// when it is null.
  void openAlarm({int? index}) {
    saved.value = false;
    clearSaveFailure();
    editingIndex.value = index;
    alarmSheetOpen.value = true;
  }

  /// Closes the edit sheet.
  void closeAlarm() {
    clearSaveFailure();
    alarmSheetOpen.value = false;
  }

  /// Forgets the failed write: the values it would resend are no longer the
  /// ones on screen.
  void clearSaveFailure() {
    saveFailed.value = false;
    _failedWrite = null;
  }

  /// Opens the delete all confirmation.
  void askDeleteAll() {
    saved.value = false;
    clearSaveFailure();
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
      await runManualSyncPromptingBluetooth(_sync);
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
    _band.endOwnerHold();
    if (_writing) return false;
    _writing = true;
    saving.value = true;
    saveFailed.value = false;
    saved.value = false;
    try {
      await write();
      status.value = LoadStatus.ready;
      saved.value = true;
      _failedWrite = null;
      return true;
    } catch (error) {
      AppLogger.instance.log('Alarms save failed', tag: _logTag, error: error);
      saveError = error is StrapAlarmException ? error.reason : null;
      saveFailed.value = true;
      _failedWrite = write;
      return false;
    } finally {
      saving.value = false;
      _writing = false;
    }
  }
}
