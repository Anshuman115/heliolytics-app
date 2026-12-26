import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_lock.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';

/// The Strap page states OpenPencil draws, in manifest order.
enum StrapPageState {
  connected,
  readyNeverSynced,
  batteryUnknown,
  uploadComplete,
  spo2Loading,
  applying,
  strapUnknown,
  mismatch,
  uploadFailed,
  statusUnavailable,
  spo2Error,
  disconnected,
  connecting,
  syncing,
  syncError,
  keyRequired,

  /// A run is open but no kind has been reached yet.
  preparing,

  /// The link dropped after some kinds were pulled.
  linkDropped,

  /// The upload waits for a network, or is held by the upload choices.
  uploadWaiting,

  /// The server refused this phone's sign-in, so nothing can be sent.
  signedOut,

  /// The link dropped before any kind was pulled.
  syncInterrupted,

  /// The run stopped without a typed cause or server answer.
  syncFailed,
  settingsFailed,
  strapBusy,

  /// The phone's Bluetooth is off.
  bluetoothOff,

  /// Android does not let the app reach nearby devices.
  permissionMissing,
}

/// What the low-alert row draws after the label.
enum StrapThresholdValue {
  /// The app's chosen threshold, drawn as a percentage.
  chosen,

  /// The strap answered without a threshold.
  notSet,

  /// The settings read failed.
  failed,

  /// The strap's settings were not read yet; nothing is chosen to show.
  unread,
}

/// The caption under the threshold choices.
enum StrapHealthCaption {
  /// The strap settings were never read this session.
  neverRead,
  reading,
  applying,
  agrees,
  mismatch,

  /// The strap answered but reported no threshold.
  strapUnknown,
  failed,
}

/// A write from the Strap page that did not land. [message] is the service's
/// reason; [unconfirmed] is true when the strap did not hold the value.
typedef StrapSettingFailure = ({
  StrapHealthSetting setting,
  String? message,
  bool unconfirmed,
});

/// The Strap page: connection, sync and the health settings card.
class StrapController extends GetxController {
  StrapController({
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required StrapHealthConfigService health,
    required AuthKeyStorage auth,
    required FindDeviceService find,
    required StrapAlarmService alarms,
    required SetupPermissions permissions,
    required StrapHealthSettingsService settings,
    required StrapDetectionService detection,
    required ServerConnection server,
    DateTime Function()? now,
  }) : _band = band,
       _sync = sync,
       _health = health,
       _auth = auth,
       _find = find,
       _alarms = alarms,
       _permissions = permissions,
       _settings = settings,
       _detection = detection,
       _server = server,
       _now = now ?? DateTime.now {
    _lastConfig = health.state.value.config;
  }

  /// The threshold picked when the user has saved none. OpenPencil draws it selected.
  static const int defaultLowAlert = 85;

  static const String _logTag = 'strap';

  /// The readings that get a card while the strap reports them off.
  static const List<StrapHealthSetting> _recordedReadings = [
    StrapHealthSetting.interval,
    StrapHealthSetting.detailedSleep,
    StrapHealthSetting.stress,
    StrapHealthSetting.sleepBreathing,
  ];

  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final StrapHealthConfigService _health;
  final AuthKeyStorage _auth;
  final FindDeviceService _find;
  final StrapAlarmService _alarms;
  final SetupPermissions _permissions;
  final StrapHealthSettingsService _settings;
  final StrapDetectionService _detection;
  final ServerConnection _server;
  final DateTime Function() _now;

  final RxBool _readingSettings = false.obs;

  /// The setting being written from this page; null when none is.
  final Rxn<StrapHealthSetting> writing = Rxn<StrapHealthSetting>();

  final Rxn<StrapSettingFailure> _settingFailure = Rxn<StrapSettingFailure>();

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Future<void>? _loading;
  Future<void>? _resend;

  /// True when the stored strap status could not be read at all.
  bool _statusReadFailed = false;

  /// The last health settings the strap reported, kept for the disconnected
  /// frames that still draw them.
  HealthConfigSnapshot? _lastConfig;

  /// True once a connection attempt to the strap failed in this app session
  /// and no link has opened or started opening since.
  bool _attemptFailed = false;

  /// The sync progress seen before the last run stopped; null until one runs.
  int? _lastRunningProgress;

  /// The failed run whose strap settings were read again since; it no longer
  /// describes the strap.
  SyncRunOutcome? _settingsReadSince;

  /// Why the last Upload or Read again did nothing; null when it acted.
  final RxnString refusal = RxnString();

  /// True for a few seconds after [readAgain] succeeds. The values are mostly
  /// the same as before, so without it the tap seems to do nothing.
  final RxBool justRead = false.obs;
  Timer? _justReadTimer;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;
  final RxBool hasKey = true.obs;
  final RxBool hasMac = true.obs;
  final RxnString strapName = RxnString();
  final RxnString strapMac = RxnString();
  final RxnInt batteryPercent = RxnInt();

  /// When the last full sync finished, the same time Today and You show.
  Rxn<DateTime> get lastSyncAt => _sync.lastSyncDone;

  /// The time the relative sync line reads. The view moves it each minute and
  /// on resume, so the line never keeps the age it had when the app slept.
  late final Rx<DateTime> clock = _now().obs;

  /// The phone's Bluetooth state; null before the first read.
  final Rx<BandRadioState?> bluetoothState = Rx<BandRadioState?>(null);

  /// What the phone says about the Nearby devices permission; null before the
  /// first read.
  final Rxn<SetupPermissionStatus> nearby = Rxn<SetupPermissionStatus>();

  /// True when only the phone's settings can allow nearby devices.
  bool get nearbyBlocked => nearby.value == SetupPermissionStatus.blocked;

  /// Radio events the stream has reported. A radio read that began before an
  /// event is older than it, so it never overwrites the state the event set.
  int _radioEvents = 0;

  /// Completes when the first [load] finishes; tests use it.
  Future<void> get loaded => _loading ?? Future<void>.value();

  @override
  void onInit() {
    super.onInit();
    _noteAttempt(_band.snapshot.value);
    _subscriptions.addAll([
      _band.snapshot.listen(_onBand),
      _sync.run.listen(_onRun),
      _sync.kinds.listen((_) => update()),
      _health.state.listen(_onHealth),
      _band.bluetoothChanges.listen(_onBluetooth),
      _band.batteryStatus.listen(_onBattery),
    ]);
    // The view creates this controller from inside an Obx build. The first
    // read writes the health settings state that Obx watches, and a write
    // during a build throws, so it waits until the build has returned.
    _loading = Future<void>.microtask(load);
  }

  /// Reads the stored strap status and, when the strap is already connected,
  /// the health settings. Each read fails on its own.
  Future<void> load() async {
    loadStatus.value = LoadStatus.loading;
    _statusReadFailed = false;
    final health = _readHealthIfConnected();
    await Future.wait([
      _readIdentity(),
      _readBattery(),
      _readNearby(),
      _readBluetooth(),
      health,
    ]);
    // A health read may have connected and saved a fresh level.
    await _readBattery();
    loadStatus.value = _statusReadFailed ? LoadStatus.failed : LoadStatus.ready;
    update();
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. unreadable stored status,
  /// 2. an auth key is missing or was rejected,
  /// 3. the link is opening,
  /// 4. a sync run is in flight (preparing until a kind is reached),
  /// 5. the health settings are being read or written,
  /// 6. the last run failed (by its typed cause first), could not upload
  ///    (signed out before any other reason), or completed just now on a
  ///    connected strap, or bytes are held for a retry,
  /// 7. a connected strap's health and battery,
  /// 8. a disconnected strap that never synced, or that has history.
  StrapPageState get state {
    if (loadStatus.value == LoadStatus.failed) {
      return StrapPageState.statusUnavailable;
    }
    if (!hasKey.value || _band.automaticConnectBlocked) {
      return StrapPageState.keyRequired;
    }
    final band = _band.snapshot.value;
    if (band.isConnecting) return StrapPageState.connecting;
    final run = _sync.run.value;
    if (run.isRunning) {
      return kinds.hasRun && !kinds.started
          ? StrapPageState.preparing
          : StrapPageState.syncing;
    }
    // First, because Android refuses to turn Bluetooth on without it.
    if (nearby.value case final status?
        when status != SetupPermissionStatus.granted) {
      return StrapPageState.permissionMissing;
    }
    if (bluetoothState.value == BandRadioState.off) {
      return StrapPageState.bluetoothOff;
    }
    if (band.isConnected) {
      final phase = healthState.phase;
      if (phase == StrapHealthConfigPhase.loading) {
        return StrapPageState.spo2Loading;
      }
      if (phase == StrapHealthConfigPhase.applying) {
        return StrapPageState.applying;
      }
    }
    final outcome = run.outcome;
    // A refusal for a radio that is ready again says nothing about now.
    final radioBack =
        bluetoothState.value == BandRadioState.ready &&
        outcome is SyncFailed &&
        (outcome.cause == SyncFailureCause.bluetoothOff ||
            outcome.cause == SyncFailureCause.permissionMissing);
    final settingsBack =
        outcome is SyncFailed &&
        outcome.cause == SyncFailureCause.strapSettings &&
        identical(outcome, _settingsReadSince);
    if (outcome is SyncFailed && !radioBack && !settingsBack) {
      switch (outcome.cause) {
        case SyncFailureCause.bandBusy:
          return StrapPageState.strapBusy;
        case SyncFailureCause.strapSettings:
          return StrapPageState.settingsFailed;
        case SyncFailureCause.linkDropped:
          return kinds.doneCount > 0
              ? StrapPageState.linkDropped
              : StrapPageState.syncInterrupted;
        case SyncFailureCause.cancelled:
          return StrapPageState.syncInterrupted;
        case SyncFailureCause.bluetoothOff:
          return StrapPageState.bluetoothOff;
        case SyncFailureCause.permissionMissing:
          return StrapPageState.permissionMissing;
        case SyncFailureCause.other:
          break;
      }
      if (_signedOut && (outcome.hasPendingUpload || !outOfRange)) {
        return StrapPageState.signedOut;
      }
      // A strap that was not reached is out of range, as Today says; the
      // export did not fail.
      if (outOfRange &&
          !outcome.hasPendingUpload &&
          outcome.failureType == null) {
        return StrapPageState.disconnected;
      }
      if (outcome.hasPendingUpload) {
        // Held by the upload choices, or no server answer: the network is
        // down.
        return outcome.isWaiting ||
                (outcome.failureType == null && kinds.hasRun)
            ? StrapPageState.uploadWaiting
            : StrapPageState.uploadFailed;
      }
      return outcome.failureType == null
          ? StrapPageState.syncFailed
          : StrapPageState.syncError;
    }
    // `Upload complete · Synced just now` holds only for under a minute, on a
    // strap that is still connected.
    final ago = syncedAgo;
    if (outcome is SyncAccepted &&
        band.isConnected &&
        ago != null &&
        ago.inMinutes < 1) {
      return StrapPageState.uploadComplete;
    }
    if (hasPendingUpload) {
      if (_signedOut) return StrapPageState.signedOut;
      return uploadHeld
          ? StrapPageState.uploadWaiting
          : StrapPageState.uploadFailed;
    }
    if (band.isConnected) {
      final phase = healthState.phase;
      final reported = lowAlertReported;
      if (phase == StrapHealthConfigPhase.error) {
        return StrapPageState.spo2Error;
      }
      if (phase == StrapHealthConfigPhase.ready && reported == null) {
        return StrapPageState.strapUnknown;
      }
      if (phase == StrapHealthConfigPhase.ready &&
          reported != null &&
          reported != lowAlertChoice) {
        return StrapPageState.mismatch;
      }
      if (batteryPercent.value == null) {
        return StrapPageState.batteryUnknown;
      }
      return StrapPageState.connected;
    }
    if (lastSyncAt.value == null) return StrapPageState.readyNeverSynced;
    return StrapPageState.disconnected;
  }

  bool get _signedOut => _server.status.value == ServerStatus.signedOut;

  /// True while a link to the strap is open. A held upload says nothing about
  /// the link.
  bool get linked => _band.snapshot.value.isConnected;

  /// True when a key is saved and the strap refused it.
  bool get keyRejected => hasKey.value && _band.automaticConnectBlocked;

  /// True when the strap was tried and not reached in this app session: the
  /// only time the page may say it is out of range. Before any attempt, the
  /// strap is merely not connected yet.
  bool get outOfRange => _attemptFailed;

  /// The last sync of each kind.
  SyncKindsSnapshot get kinds => _sync.kinds.value;

  /// True when the battery card draws the per-kind dots: a run has been seen
  /// and the page shows its progress or its result.
  bool get kindsHero =>
      kinds.hasRun &&
      switch (state) {
        StrapPageState.syncing ||
        StrapPageState.preparing ||
        StrapPageState.uploadComplete ||
        StrapPageState.linkDropped ||
        StrapPageState.uploadWaiting => true,
        _ => false,
      };

  /// The health settings service state, including its own load and error.
  StrapHealthConfigState get healthState => _health.state.value;

  /// The settings the card draws: the live read, or the last read while the
  /// link is idle after a drop.
  HealthConfigSnapshot? get healthConfig {
    final current = healthState.config;
    if (current != null) return current;
    return healthState.phase == StrapHealthConfigPhase.idle
        ? _lastConfig
        : null;
  }

  /// The low-alert segment drawn as selected: the user's saved choice, else
  /// what the strap reports (the user never chose, so there is nothing to
  /// disagree with), else the default.
  int get lowAlertChoice =>
      healthState.desired.lowAlert ?? lowAlertReported ?? defaultLowAlert;

  /// The segment drawn as selected; null while the strap's settings are not
  /// read, so no value is drawn as if the strap confirmed it.
  int? get lowAlertSelected => allDayUnread ? null : lowAlertChoice;

  /// The low-alert segments: off and the strap's own choices. Before they are
  /// read, only the value already known.
  List<int> get lowAlertChoices {
    final offered = _settings.choices(StrapHealthSetting.lowSpo2Alert);
    if (offered.isNotEmpty) return [0, ...offered];
    return [?(healthState.desired.lowAlert ?? lowAlertReported)];
  }

  /// The readings the strap reports as off.
  List<StrapHealthSetting> get readingsOff => [
    for (final setting in _recordedReadings)
      if (_settings.reading(setting) is StrapHealthOff) setting,
  ];

  /// Whether the strap shares its live heart rate; null when not reported.
  bool? get sharing =>
      switch (_settings.reading(StrapHealthSetting.broadcast)) {
        StrapHealthNotReported() => null,
        StrapHealthOff() => false,
        _ => true,
      };

  /// The last workout detection value the strap accepted from this app.
  bool? get workoutDetection => _detection.enabled.value;

  /// The last failed write of [setting]; null when it did not fail.
  StrapSettingFailure? settingFailureFor(StrapHealthSetting setting) {
    final failure = _settingFailure.value;
    return failure?.setting == setting ? failure : null;
  }

  /// Turns a reading on: every minute, or the first choice, where the strap
  /// offers choices.
  Future<void> turnOn(StrapHealthSetting setting) => _write(setting, () {
    final offered = _settings.choices(setting);
    if (offered.isEmpty) return _settings.setSwitch(setting, true);
    return _settings.setValue(
      setting,
      offered.contains(strapHrIntervalEveryMinute)
          ? strapHrIntervalEveryMinute
          : offered.first,
    );
  });

  Future<void> toggleSharing() async {
    final on = sharing;
    if (on == null) return;
    await _write(
      StrapHealthSetting.broadcast,
      () => _settings.setSwitch(StrapHealthSetting.broadcast, !on),
    );
  }

  /// The strap's alarm list as last read; null until one read succeeded.
  StrapAlarmList? get alarmList => _alarms.list.value;

  /// How long ago the last sync finished, or null when it never ran.
  Duration? get syncedAgo {
    final at = lastSyncAt.value;
    return at == null ? null : clock.value.difference(at);
  }

  /// Reads the clock again, so [syncedAgo] moves on.
  void tick() => clock.value = _now();

  /// The app is back: the permission or Bluetooth may have been changed in the
  /// phone's settings.
  void resumed() {
    tick();
    unawaited(_readNearby());
    unawaited(_readBluetooth());
  }

  /// The operation that held the strap when the last run was refused, or null
  /// when none did.
  BandSessionOp? get busyHeldBy => lastFailure?.heldBy;

  /// What the strap reported, or null when it reported nothing.
  int? get lowAlertReported => healthConfig?.spo2LowAlert;

  /// The app's all-day choice, falling back to the strap's report.
  bool get allDayChoice =>
      healthState.desired.allDay ?? healthConfig?.spo2AllDay ?? false;

  bool? get allDayReported => healthConfig?.spo2AllDay;

  /// True while the strap's settings have not been read in this app session,
  /// so the all-day switch has no value to show.
  bool get allDayUnread =>
      healthState.phase == StrapHealthConfigPhase.idle && healthConfig == null;

  /// Point 5 of the ticket: the value beside the low-alert label.
  StrapThresholdValue get thresholdValue {
    final phase = healthState.phase;
    if (phase == StrapHealthConfigPhase.error) {
      return StrapThresholdValue.failed;
    }
    if (allDayUnread) return StrapThresholdValue.unread;
    final config = healthConfig;
    if ((phase == StrapHealthConfigPhase.ready ||
            phase == StrapHealthConfigPhase.idle) &&
        config != null &&
        config.spo2LowAlert == null) {
      return StrapThresholdValue.notSet;
    }
    if (phase == StrapHealthConfigPhase.ready && config == null) {
      return StrapThresholdValue.notSet;
    }
    return StrapThresholdValue.chosen;
  }

  /// The caption under the segment.
  StrapHealthCaption get healthCaption {
    final phase = healthState.phase;
    switch (phase) {
      case StrapHealthConfigPhase.loading:
        return StrapHealthCaption.reading;
      case StrapHealthConfigPhase.applying:
        return StrapHealthCaption.applying;
      case StrapHealthConfigPhase.error:
        return StrapHealthCaption.failed;
      case StrapHealthConfigPhase.ready:
      case StrapHealthConfigPhase.idle:
        break;
    }
    final reported = lowAlertReported;
    if (reported == null) {
      return phase == StrapHealthConfigPhase.idle
          ? StrapHealthCaption.neverRead
          : StrapHealthCaption.strapUnknown;
    }
    return reported == lowAlertChoice
        ? StrapHealthCaption.agrees
        : StrapHealthCaption.mismatch;
  }

  /// True while fetched bytes wait for a manual upload retry.
  bool get hasPendingUpload => _sync.hasPendingUpload;

  /// True while those bytes wait because of the upload choices.
  bool get uploadHeld =>
      _sync.uploadHeld || (lastFailure?.serverNeedsTime ?? false);

  /// True while those bytes wait for Wi-Fi.
  bool get uploadWaitsForWifi => _sync.uploadHold == UploadHold.waitingForWifi;

  /// The last run, or null before one starts.
  SyncRunOutcome? get lastOutcome => _sync.run.value.outcome;

  /// The last upload failure, when the run stopped on one.
  SyncFailed? get lastFailure {
    final outcome = lastOutcome;
    return outcome is SyncFailed ? outcome : null;
  }

  /// True when the last upload found the phone with no network at all.
  bool get uploadOffline => lastFailure?.message == noInternetMessage;

  /// Why the server refused the upload, when it answered.
  ApiFailureType? get failureType => lastFailure?.failureType;

  /// The progress the last run had reached when it stopped, if it got anywhere.
  int? get failureProgressPct {
    final progress = _lastRunningProgress;
    return lastFailure != null && progress != null && progress > 0
        ? progress
        : null;
  }

  /// The kind the fetch is reading now, from the same run snapshot Today and
  /// Sync details read; null outside the fetch.
  SyncKind? get syncKind => _sync.run.value.kind;

  /// When the current run began; null when none is open.
  DateTime? get runStartedAt => _sync.run.value.startedAt;

  /// How far the current run has got, 0 to 100.
  int get syncProgressPct => _sync.run.value.progressPct;

  /// True while the run only sends data to the server.
  bool get uploading => _sync.run.value.isUploading;

  /// The remaining whole minutes, or null before five per cent or when idle.
  int? get syncEstimateMinutes {
    final run = _sync.run.value;
    final startedAt = run.startedAt;
    if (!run.isRunning || startedAt == null) return null;
    final remaining = estimateSyncRemaining(
      elapsed: _now().difference(startedAt),
      progressPct: run.progressPct,
    );
    return remaining?.inMinutes;
  }

  /// True while a sync, a connect or a settings read or write is running, when
  /// a change to the strap's settings would be dropped.
  bool get settingsLocked =>
      healthState.isBusy ||
      _sync.run.value.isRunning ||
      _band.snapshot.value.isConnecting ||
      _readingSettings.value ||
      writing.value != null;

  /// Runs the one manual sync policy: a delta is always checked, a running
  /// operation is joined, and Bluetooth off is explained.
  Future<void> syncNow() =>
      _run(() => withManualSyncFeedback(_sync.manualSync()));

  /// Asks the phone to turn Bluetooth on; the sync runs once the radio
  /// reports ready.
  Future<void> turnBluetoothOn() =>
      _run(() => withManualSyncFeedback(_sync.turnBluetoothOnAndSync()));

  /// Asks for the Nearby devices permission and syncs once it is given. After
  /// a final refusal Android shows no dialog, so this opens the phone's
  /// settings instead.
  Future<void> allowNearby() async {
    try {
      if (nearbyBlocked) {
        await _permissions.openSettings();
        return;
      }
      await _permissions.requestNearby();
    } catch (error) {
      _log('Strap permission request failed', error);
    }
    await _readNearby();
    if (nearby.value == SetupPermissionStatus.granted) await syncNow();
  }

  /// Sends the held upload again, without the strap. A second tap joins the
  /// send that is open.
  Future<void> retryUpload() =>
      _resend ??= _retryUpload().whenComplete(() => _resend = null);

  Future<void> _retryUpload() => _run(() async {
    final outcome = await _sync.retryLastUpload();
    // A refusal is not published on the run, so the page says it here.
    if (outcome is SyncFailed && !identical(outcome, lastOutcome)) {
      refusal.value = outcome.message;
    }
    return outcome;
  });

  /// Saves and applies the all-day SpO2 choice.
  Future<void> setAllDay(bool on) => _health.setAllDay(on);

  /// Saves and applies the low-alert threshold.
  Future<void> setLowAlert(int value) => _health.setLowAlert(value);

  /// Re-reads the strap's health settings; may connect the strap.
  Future<void> readAgain() async {
    refusal.value = null;
    justRead.value = false;
    final holder = _band.snapshot.value.activeOp;
    if (!BandSessionOp.strapConfig.canShareLinkHeldBy(holder)) {
      final reason = blockedReason(BandSessionOp.strapConfig, holder);
      if (reason != null) {
        refusal.value = reason;
        return;
      }
    }
    await _guard('Strap health read failed', () => _health.load());
    _settingFailure.value = null;
    unawaited(_refreshSettings());
    await _readBattery();
    if (isClosed) return;
    if (healthState.phase == StrapHealthConfigPhase.ready) {
      justRead.value = true;
      _justReadTimer?.cancel();
      _justReadTimer = Timer(
        const Duration(seconds: 3),
        () => justRead.value = false,
      );
    }
    update();
  }

  /// True while the strap buzzes so it can be found.
  RxBool get finding => _find.finding;

  /// Why the last Find command failed; null when it did not.
  Rxn<FindDeviceFailure> get findFailure => _find.failure;

  /// Forgets the last Find failure, which is shown once.
  void clearFindFailure() => _find.failure.value = null;

  /// Starts the Find buzz, or stops it while it runs. A new tap clears the
  /// last failure line.
  Future<void> findDevice() {
    clearFindFailure();
    return finding.value ? _find.stop() : _find.start();
  }

  /// Reads the name and pairing again after another strap page changed them.
  /// A new key also ends a rejection, which no observed value carries.
  Future<void> refreshIdentity() async {
    await _readIdentity();
    if (!isClosed) loadStatus.refresh();
  }

  /// Retries the stored status read.
  Future<void> retryStatus() => load();

  Future<void> _run(Future<SyncRunOutcome> Function() action) async {
    refusal.value = null;
    await _guard('Strap sync failed', action);
    await _readNearby();
    await _readBluetooth();
    await _readBattery();
    update();
  }

  Future<void> _readNearby() async {
    try {
      nearby.value = await _permissions.nearbyStatus();
    } catch (error) {
      _log('Strap permission state failed', error);
    }
  }

  Future<void> _readBluetooth() async {
    // An event that lands while the read is in flight is newer than its
    // answer, so the answer is dropped.
    final radioEvents = _radioEvents;
    try {
      final read = await _band.bluetoothState();
      if (radioEvents == _radioEvents) bluetoothState.value = read;
    } catch (error) {
      _log('Strap Bluetooth state failed', error);
    }
  }

  Future<void> _readHealthIfConnected() async {
    if (!_band.snapshot.value.isConnected) return;
    if (_sync.run.value.isRunning) return;
    await _guard('Strap health read failed', () => _health.load());
    unawaited(_refreshSettings());
  }

  /// Reads the whole health group, which the reading cards, the sharing row
  /// and the SpO2 choices draw.
  Future<void> _refreshSettings() async {
    if (_readingSettings.value) return;
    if (!_band.snapshot.value.isConnected || _sync.run.value.isRunning) return;
    _readingSettings.value = true;
    await _guard('Strap settings read failed', _settings.refresh);
    _readingSettings.value = false;
  }

  Future<void> _write(
    StrapHealthSetting setting,
    Future<List<StrapHealthUnconfirmed>> Function() write,
  ) async {
    if (writing.value != null) return;
    writing.value = setting;
    _settingFailure.value = null;
    try {
      final unconfirmed = await write();
      if (unconfirmed.any((value) => value.setting == setting)) {
        _settingFailure.value = (
          setting: setting,
          message: null,
          unconfirmed: true,
        );
      }
    } on StrapHealthSettingsFailure catch (error) {
      _settingFailure.value = (
        setting: setting,
        message: error.message,
        unconfirmed: false,
      );
    } catch (error) {
      _log('Strap setting write failed', error);
      _settingFailure.value = (
        setting: setting,
        message: null,
        unconfirmed: false,
      );
    } finally {
      writing.value = null;
    }
  }

  Future<void> _readIdentity() async {
    try {
      hasKey.value = await _auth.hasKey();
      hasMac.value = await _auth.hasMac();
    } catch (error) {
      _statusReadFailed = true;
      _log('Strap status failed', error);
      return;
    }
    try {
      strapName.value = await _auth.readName();
      strapMac.value = await _auth.readMac();
    } catch (error) {
      _statusReadFailed = true;
      _log('Strap identity failed', error);
    }
  }

  Future<void> _readBattery() async {
    try {
      final saved = await _auth.readBattery();
      batteryPercent.value = _band.batteryStatus.value?.level ?? saved;
    } catch (error) {
      _log('Strap battery failed', error);
    }
  }

  Future<void> _guard(String message, Future<void> Function() body) async {
    try {
      await body();
    } catch (error) {
      _log(message, error);
    }
  }

  void _onBand(BandSessionSnapshot next) {
    _noteAttempt(next);
    update();
  }

  /// Remembers a failed connection attempt until the link opens or the next
  /// attempt starts. An explicit disconnect leaves it as it was.
  void _noteAttempt(BandSessionSnapshot band) {
    if (band.isConnected || band.isConnecting) {
      _attemptFailed = false;
    } else if (band.linkState == BandLinkState.error &&
        band.failure == BandFailure.unreachable) {
      _attemptFailed = true;
    }
  }

  void _onRun(SyncRunSnapshot next) {
    if (next.isRunning) _lastRunningProgress = next.progressPct;
    // A run the page did not start (the shell's automatic sync) may have
    // moved the battery, and the last sync time is read against the clock.
    if (next.hasEnded) {
      // The run may have connected the strap after the page opened.
      if (_settings.group.value == null) unawaited(_refreshSettings());
      unawaited(_readBattery());
      tick();
    }
    update();
  }

  void _onBattery(StrapBatteryStatus? status) {
    if (status != null) batteryPercent.value = status.level;
    update();
  }

  void _onHealth(StrapHealthConfigState next) {
    if (next.config != null) _lastConfig = next.config;
    if (next.phase == StrapHealthConfigPhase.ready) {
      _settingsReadSince = lastOutcome;
    }
    update();
  }

  void _onBluetooth(BandRadioState next) {
    _radioEvents++;
    bluetoothState.value = next;
    update();
  }

  void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: _logTag, error: error);

  @override
  void onClose() {
    _justReadTimer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.onClose();
  }
}
