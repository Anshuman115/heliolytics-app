import 'dart:async';

import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';

/// The Off-body reminder states OpenPencil draws, in manifest order. A write is
/// running, a saved toast is showing and the last write failed are reports
/// over whichever setting state is on screen, not states of their own.
enum StrapOffBodyPageState { on, off, strapOffline, phoneNoteBlocked }

/// Strap › Off-body reminder: whether the strap buzzes when it leaves the
/// wrist, and whether the phone shows its own note.
///
/// The strap switch and the phone note come from [StrapOffBodyService]. The phone note blocked banner comes from
/// [NotificationPermission]; the strap offline state from the strap link.
class StrapOffBodyController extends GetxController {
  StrapOffBodyController({
    required StrapOffBodyService offBody,
    required NotificationPermission notifications,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    Future<bool> Function()? notificationsBlocked,
    Future<void> Function()? openSettings,
  }) : _offBody = offBody,
       _blocked =
           notificationsBlocked ??
           (() async =>
               !await Permission.notification.shouldShowRequestRationale),
       _openSettings = openSettings ?? openAppSettings,
       _notifications = notifications,
       _band = band,
       _sync = sync;

  static const String _logTag = 'off-body';

  final StrapOffBodyService _offBody;
  final NotificationPermission _notifications;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;

  /// After a refused request, true when Android will not ask again.
  final Future<bool> Function() _blocked;
  final Future<void> Function() _openSettings;

  /// The setting read; null until it reads.
  final Rxn<StrapOffBodyReminder> reminder = Rxn<StrapOffBodyReminder>();

  /// The read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// Whether the phone still allows its notes; true until the read says else.
  final RxBool notesGranted = true.obs;

  /// True while a write runs.
  final RxBool saving = false.obs;

  /// True when the last write failed; the values keep what they had.
  final RxBool saveFailed = false.obs;

  /// True after a write lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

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

  /// Reads the setting and the phone's note switch. Each call is a new read;
  /// an older reply never replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    try {
      final read = await _offBody.fetch();
      final granted = await _notifications.isGranted();
      if (generation != _generation) return;
      reminder.value = read;
      notesGranted.value = granted;
      status.value = LoadStatus.ready;
    } on ApiException {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Off-body read failed',
        tag: _logTag,
        error: error,
      );
      status.value = LoadStatus.failed;
    }
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. the phone will not show its note while the strap switch is not off
  ///    and the phone note switch is on,
  /// 2. the strap is disconnected while the last read stays on screen,
  /// 3. the buzz is off,
  /// 4. the buzz is on.
  ///
  /// Before the first read the strap counts as connected and the buzz as on,
  /// so the page draws the setting it last held.
  StrapOffBodyPageState get state {
    final current = reminder.value;
    if (current != null &&
        current.buzz != false &&
        current.phoneNote &&
        !notesGranted.value) {
      return StrapOffBodyPageState.phoneNoteBlocked;
    }
    if (current != null && !strapConnected) {
      return StrapOffBodyPageState.strapOffline;
    }
    if (current != null && current.buzz == false) {
      return StrapOffBodyPageState.off;
    }
    return StrapOffBodyPageState.on;
  }

  /// True when the strap could not report its switch because another task
  /// holds the link, so the page offers another read instead of calling the
  /// switch unsupported.
  bool get strapBusy =>
      strapConnected &&
      reminder.value != null &&
      reminder.value!.buzz == null &&
      _band.snapshot.value.activeOp != BandSessionOp.none;

  /// Whether the strap buzzes when it leaves the wrist; null before the read.
  bool? get buzz => reminder.value?.buzz;

  /// False once a read shows the strap does not report its switch; the page
  /// then explains instead of offering it.
  bool get strapSwitchReported =>
      reminder.value == null || reminder.value!.buzz != null;

  /// Whether the phone shows its own note; null before the read.
  bool? get phoneNote => reminder.value?.phoneNote;

  /// When the strap was last seen on the wrist, in IST; null when unknown.
  DateTime? get onWristAt {
    final raw = reminder.value?.onWristAt;
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? null : istWallClock(parsed.toUtc());
  }

  /// The strap's last on-wrist time as local `HH:MM`; null when unknown.
  String? get onWristTime => _clockTime(onWristAt);

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The phone note switch with permission applied: a blocked phone draws
  /// its switch off, whatever the setting holds.
  bool get shownPhoneNote =>
      phoneNote != null && notesGranted.value && phoneNote!;

  /// Turns the strap buzz on or off.
  Future<bool> setBuzz(bool value) => _write(() async {
    reminder.value = await _offBody.setBuzz(value);
  });

  /// Turns the phone note on or off.
  Future<bool> setPhoneNote(bool value) => _write(() async {
    reminder.value = await _offBody.setPhoneNote(value);
  });

  /// Sends the failed write again: the same values the user chose, so a
  /// retry after a partial write completes it.
  Future<bool> retrySave() async {
    final write = _failedWrite;
    if (write == null) return false;
    return _write(write);
  }

  /// Hides the saved and failed toasts.
  void dismissSaved() {
    saved.value = false;
    saveFailed.value = false;
  }

  /// Asks the phone for its note switch again, then reads again. A failure
  /// is logged and leaves the page as it was.
  Future<void> allowNotifications() async {
    try {
      await _notifications.request();
      if (!await _notifications.isGranted() && await _blocked()) {
        await _openSettings();
      }
    } catch (error) {
      AppLogger.instance.log(
        'Off-body allow failed',
        tag: _logTag,
        error: error,
      );
    }
    await load();
  }

  /// Asks the strap to connect, then reads the setting again. Another call
  /// while one runs returns the open one. A failure is logged and leaves
  /// the page as it was.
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
        'Off-body connect failed',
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
      AppLogger.instance.log(
        'Off-body save failed',
        tag: _logTag,
        error: error,
      );
      saveFailed.value = true;
      _failedWrite = write;
      return false;
    } finally {
      saving.value = false;
      _writing = false;
    }
  }

  static String? _clockTime(DateTime? at) {
    if (at == null) return null;
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
