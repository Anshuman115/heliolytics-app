import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';

/// The wake buzz states OpenPencil draws, in priority order.
enum WakeBuzzPageState {
  /// The strap's alarms are being read and none has been read yet.
  reading,

  /// No read has succeeded: the strap did not answer or cannot be reached.
  notRead,

  /// The strap does not answer now; the last read stays on screen.
  strapLost,

  /// The strap answered and holds no alarm.
  noAlarms,

  /// The named alarm is off.
  off,

  /// The named alarm is on.
  on,
}

/// Sleep › Wake buzz: one of the strap's alarms, named on the page. Buzz at
/// the time is that alarm's enabled bit and smart wake is that alarm's own
/// flag, both read from the strap. There is no global wake switch and the
/// phone keeps only which alarm the page is about.
///
/// The page state priority is: reading, not read, strap lost (the last read
/// stays), no alarms, off, on.
class WakeBuzzController extends GetxController {
  WakeBuzzController({
    required NotesService notes,
    required WakeBuzzStorage settings,
    required StrapAlarmService alarms,
    required BandSessionService band,
    String Function()? today,
  }) : _notes = notes,
       _settings = settings,
       _alarms = alarms,
       _band = band,
       _today = today ?? todayDayKey;

  /// The row's hand note slot.
  static const String noteSlot = 'sleep.wake-buzz';

  final NotesService _notes;
  final WakeBuzzStorage _settings;
  final StrapAlarmService _alarms;
  final BandSessionService _band;
  final String Function() _today;

  /// The alarm read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True while a write runs; other edits wait.
  final RxBool writing = false.obs;

  /// The last write the strap did not take, waiting for a retry.
  final Rxn<Future<Object?> Function()> failedWrite =
      Rxn<Future<Object?> Function()>();

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The day the page is reading; a load that started on another day
  /// publishes nothing.
  final RxString dayKey = ''.obs;

  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the strap's alarms and the hand note in parallel. A failed alarm
  /// read leaves the last list, if any, and shows as not read or strap lost.
  Future<void> load() async {
    final day = _today();
    dayKey.value = day;
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final notesFuture = _readNotes(day);
    try {
      await _alarms.read();
      if (generation == _generation) status.value = LoadStatus.ready;
    } catch (error) {
      AppLogger.instance.log(
        'Wake buzz alarm read failed',
        tag: 'wake_buzz',
        error: error,
      );
      if (generation == _generation) status.value = LoadStatus.failed;
    }
    await notesFuture;
  }

  void retry() => unawaited(load());

  /// The page state OpenPencil names.
  WakeBuzzPageState get pageState {
    final read = _alarms.list.value;
    if (read == null) {
      return status.value == LoadStatus.loading
          ? WakeBuzzPageState.reading
          : WakeBuzzPageState.notRead;
    }
    if (strapLost) return WakeBuzzPageState.strapLost;
    final alarm = selected;
    if (alarm == null) return WakeBuzzPageState.noAlarms;
    return alarm.enabled ? WakeBuzzPageState.on : WakeBuzzPageState.off;
  }

  /// The alarms of the last read, sorted by time; empty before a read.
  List<StrapAlarm> get alarms =>
      _alarms.list.value?.alarms ?? const <StrapAlarm>[];

  /// The alarm the page is about; see [WakeBuzzStorage.pick].
  StrapAlarm? get selected => _settings.pick(_alarms.list.value);

  /// Whether the page offers a choice: the strap holds more than one alarm.
  bool get canChoose => alarms.length > 1;

  /// Whether the strap can set smart wake on an alarm.
  bool get smartWakeSupported =>
      _alarms.list.value?.capabilities.smartWake ?? false;

  /// The selected alarm's repeat days, Monday first, seven entries.
  List<bool> get days {
    final mask = selected?.daysMask;
    return [
      for (var index = 0; index < 7; index++)
        mask != null && mask[index] == '1',
    ];
  }

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The strap cannot be reached now, or the last refresh failed, while an
  /// earlier read is on screen.
  bool get strapLost => !strapConnected || status.value == LoadStatus.failed;

  /// The server's hand note for this row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  /// Names [alarm] as the one the page is about.
  Future<void> select(StrapAlarm alarm) => _settings.setAlarmIndex(alarm.index);

  /// Buzz at the time: the selected alarm's enabled bit.
  Future<void> setEnabled(bool value) {
    final alarm = selected;
    if (alarm == null) return Future<void>.value();
    return _write(() => _alarms.setEnabled(alarm.index, value));
  }

  /// Smart wake for the selected alarm only.
  Future<void> setSmartWake(bool value) {
    final alarm = selected;
    if (alarm == null || !smartWakeSupported) return Future<void>.value();
    return _write(() => _alarms.setSmartWake(alarm.index, value));
  }

  /// Sends the failed write again.
  Future<void> retryWrite() {
    final write = failedWrite.value;
    return write == null ? Future<void>.value() : _write(write);
  }

  /// Runs one write. A second call while one runs does nothing. A failure
  /// keeps the write for a retry and reads the strap again, so the page shows
  /// what the strap holds.
  Future<void> _write(Future<Object?> Function() write) async {
    _band.endOwnerHold();
    if (writing.value) return;
    writing.value = true;
    failedWrite.value = null;
    try {
      await write();
      status.value = LoadStatus.ready;
    } catch (error) {
      AppLogger.instance.log(
        'Wake buzz write failed',
        tag: 'wake_buzz',
        error: error,
      );
      failedWrite.value = write;
      await load();
    } finally {
      writing.value = false;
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
