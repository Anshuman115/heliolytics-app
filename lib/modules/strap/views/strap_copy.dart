import 'package:heliolytics/core/widgets/bluetooth_off_copy.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_lock.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';

/// The words the Strap screen puts around its numbers.
abstract final class StrapCopy {
  static const String connectStrap = 'Connect a strap';
  static const String title = 'Strap';
  static const String separator = ' \u00b7 ';
  static const String dash = '\u2014';
  static const String percent = '%';

  static const String battery = 'BATTERY';

  /// The battery label while the level is one saved from an earlier link.
  static const String batteryLastRead = 'BATTERY \u00b7 LAST READ';
  static const String batteryEntry = 'Battery';
  static const String wearEntry = 'Wear';
  static const String queueEntry = 'Queue';
  static const String manageEntry = 'Manage';
  static const String alarmsEntry = 'Alarms';
  static const String phoneAlertsEntry = 'Phone alerts';
  static const String notReadYet = 'Not read yet';
  static const String hrAlertsEntry = 'HR alerts';
  static const String offBodyEntry = 'Off-body';
  static const String actionsEntry = 'Actions';
  static const String syncDetailsEntry = 'Sync details';
  static const String syncProgressEntry = 'Sync progress';
  static const String wakeBuzzEntry = 'Wake buzz';

  static const String syncNow = 'Sync now';
  static const String connect = 'Connect';
  static const String reconnect = 'Reconnect';
  static const String upload = 'Upload';
  static const String scan = 'Scan';
  static const String readAgain = 'Read again';
  static const String reading = 'Reading…';
  static const String readDone = 'Up to date';
  static const String findDevice = 'Find device';
  static const String stopFinding = 'Stop';
  static const String findStartFailed = "Couldn't start Find";
  static const String findStopFailed = "Couldn't stop Find";
  static const String findNotSupported = "This strap can't be found this way";
  static const String retry = 'Retry';

  static const String allDaySpo2 = 'All-day SpO2';
  static const String lowSpo2Alert = 'Low SpO2 alert';
  static const String off = 'Off';
  static const String notSet = 'not set';
  static const String settingsNotReadYet = 'Settings not read yet';
  static const String strapAgrees = 'Strap agrees';
  static const String couldNotReadSettings = 'Could not read settings';
  static const String strapReportsNothing = 'Strap reports nothing';

  static const String strapDisconnected = 'Strap disconnected';
  static const String bluetoothOffTitle = BluetoothOffCopy.title;
  static const String bluetoothOffSubline = BluetoothOffCopy.body;
  static const String turnOn = BluetoothOffCopy.turnOn;
  static const String bluetoothOffNote = 'bluetooth off';
  static const String permissionTitle = 'Permission needed';
  static const String permissionSubline =
      'Allow Nearby devices to reach the strap.';
  static const String notAllowed = 'Not allowed';
  static const String allow = 'Allow';
  static const String openSettings = 'Open settings';
  static const String outOfRange = 'Out of range';
  static const String bluetoothOff = 'Bluetooth off';
  static const String syncStopped = 'Sync stopped';
  static const String cloudRejected = 'Cloud rejected';
  static const String signedOut = 'Signed out';
  static const String signInToSend = 'Sign in to send your data.';
  static const String signIn = 'Sign in';
  static const String savedOnPhone = 'Saved on phone';
  static const String authKeyRequired = 'Auth key required';
  static const String authKeyRejected = 'Auth key rejected';
  static const String strapRefusedKey = 'The strap did not accept the saved key';
  static const String enterKeyAgain = 'Enter key again';
  static const String addKey = 'Add key';
  static const String keyUnlocksSync = '32-hex key unlocks sync';
  static const String add = 'Add';
  static const String statusUnavailable = 'Status unavailable';
  static const String couldNotReadStrap = 'Could not read the strap';
  static const String strapSettingsUnknown = 'Strap settings unknown';
  static const String uploadComplete = 'Upload complete';
  static const String uploadFailed = 'Upload failed';
  static const String serverBusy = 'server busy';
  static const String noInternet = 'no internet';
  static const String noStatus = 'No status';

  static const String unknownLevel = 'Unknown';
  static const String neverSynced = 'Never synced';
  static const String syncedJustNow = 'Synced just now';

  static const String workoutDetection = 'Workout detection';
  static const String workoutDetectionLine =
      'Finds walks, runs and other workouts by itself';
  static const String on = 'On';
  static const String notSetHere = 'Not set here';
  static const String shareHeartRate = 'Share live heart rate';
  static const String shareHeartRateLine =
      'Lets gym machines and watches read it. Uses more battery.';
  static const String turnedOffOnStrap = 'This is turned off on the strap.';
  static const String turningOn = 'Turning on\u2026';
  static const String settingNotConfirmed =
      'The strap did not confirm the change.';
  static const String settingNotChanged = 'Could not change the setting.';

  static String detectionState(bool? enabled) => switch (enabled) {
    true => on,
    false => off,
    null => notSetHere,
  };

  /// `Stress is not being recorded`, the title of a reading that is off.
  static String notRecorded(StrapHealthSetting setting) {
    final reading = switch (setting) {
      StrapHealthSetting.interval => 'Heart rate',
      StrapHealthSetting.detailedSleep => 'Detailed sleep',
      StrapHealthSetting.stress => 'Stress',
      StrapHealthSetting.sleepBreathing => 'Sleep breathing',
      _ => throw ArgumentError.value(setting, 'setting', 'not a reading'),
    };
    return '$reading is not being recorded';
  }

  static String? settingFailure(StrapSettingFailure? failure) {
    if (failure == null) return null;
    if (failure.unconfirmed) return settingNotConfirmed;
    return failure.message ?? settingNotChanged;
  }

  static const String reReads = 'Read again re-reads strap settings.';

  static const String details = 'Details';
  static const String retrySync = 'Retry sync';
  static const String preparing = 'Preparing';
  static const String syncing = 'Syncing';
  static const String syncStoppedTitle = 'Sync stopped';
  static const String uploadWaitingTitle = 'Upload waiting';
  static const String waitingForWifiTitle = 'Waiting for Wi-Fi';
  static const String syncInterruptedTitle = 'Sync interrupted';
  static const String strapLostDuringSync = 'Strap lost during sync.';
  static const String syncFailedTitle = 'Sync failed';
  static const String exportDidNotFinish = 'Export did not finish.';
  static const String strapSettingsError = 'Strap settings error';
  static const String couldNotReadSettingsLine = 'Could not read settings.';
  static const String strapUnavailable = 'Strap unavailable';
  static const String settingsUnavailable = 'Settings unavailable';
  static const String busy = 'Busy';
  static const String syncErrorStatus = 'Sync error';
  static const String lastBatteryReading = 'Last battery reading.';
  static const String noNewExport = 'No new export yet.';
  static const String showingLastSettings = 'Showing last strap settings.';
  static const String triesAgain = 'It tries again by itself.';

  /// `3 of 16`, the count under the kind dots.
  static String kindsCount(SyncKindsSnapshot kinds) =>
      '${kinds.position} of ${kinds.total}';

  /// `16 kinds`, the right side of the done status row.
  static String kindsTotal(SyncKindsSnapshot kinds) => '${kinds.total} kinds';

  /// `Link dropped \u00b7 6 of 16`, the sync stopped banner line.
  static String linkDroppedAt(SyncKindsSnapshot kinds) =>
      'Link dropped$separator${kindsCount(kinds)}';

  /// `No internet \u00b7 16 kinds ready`, the upload waiting banner line. The
  /// network is named only when the phone was found [offline], and the kinds
  /// only when a run read them.
  static String uploadWaitingLine(
    SyncKindsSnapshot kinds, {
    bool offline = false,
  }) {
    final ready = kinds.hasRun ? '${kinds.total} kinds ready' : savedOnPhone;
    return offline ? 'No internet$separator$ready' : ready;
  }

  /// `Syncing sleep`, or the bare word before a kind is reached.
  static String syncingKind(SyncKind? kind) =>
      kind == null ? syncing : '$syncing ${kind.label.toLowerCase()}';

  /// The status line inside the battery hero.
  static String status(
    StrapPageState state, {
    int progress = 0,
    SyncKind? kind,
    bool kinds = false,
    bool uploading = false,
    bool keyRejected = false,
    bool pendingUpload = false,
  }) => switch (state) {
    StrapPageState.syncing when uploading => 'Uploading',
    StrapPageState.syncing when kinds => syncingKind(kind),
    StrapPageState.preparing => preparing,
    StrapPageState.linkDropped || StrapPageState.syncFailed => syncErrorStatus,
    StrapPageState.uploadWaiting ||
    StrapPageState.uploadFailed => savedOnPhone,
    StrapPageState.signedOut => pendingUpload ? savedOnPhone : signedOut,
    StrapPageState.uploadComplete when kinds => syncedJustNow,
    StrapPageState.syncInterrupted => 'Disconnected',
    StrapPageState.settingsFailed => settingsUnavailable,
    StrapPageState.strapBusy => busy,
    StrapPageState.readyNeverSynced => 'Ready to connect',
    StrapPageState.disconnected => 'Disconnected',
    StrapPageState.bluetoothOff => bluetoothOff,
    StrapPageState.permissionMissing => notAllowed,
    StrapPageState.connecting => 'Connecting',
    StrapPageState.syncing => 'Syncing $progress$percent',
    StrapPageState.syncError => 'Sync error',
    StrapPageState.statusUnavailable => 'Sync unknown',
    StrapPageState.keyRequired => keyRejected ? 'Key rejected' : 'Key needed',
    StrapPageState.connected ||
    StrapPageState.batteryUnknown ||
    StrapPageState.uploadComplete ||
    StrapPageState.spo2Loading ||
    StrapPageState.applying ||
    StrapPageState.strapUnknown ||
    StrapPageState.mismatch ||
    StrapPageState.spo2Error => 'Connected',
  };

  /// The hand note for [state]; syncing counts the pulled per cent, or names
  /// the kind being pulled. Null when OpenPencil draws none.
  static String? note(
    StrapPageState state, {
    int progress = 0,
    SyncKind? kind,
    bool kinds = false,
    SyncKindsSnapshot? snapshot,
    bool outOfRange = false,
    bool uploading = false,
    bool pendingUpload = false,
    ApiFailureType? failure,
  }) => switch (state) {
    StrapPageState.syncing when uploading => 'sending to your server',
    StrapPageState.connected => 'in range',
    StrapPageState.readyNeverSynced => 'first sync?',
    StrapPageState.batteryUnknown => 'battery not reported',
    StrapPageState.uploadComplete when kinds =>
      'all ${snapshot?.total ?? 16} in',
    StrapPageState.uploadComplete => 'all uploaded',
    StrapPageState.spo2Loading => 'reading settings',
    StrapPageState.applying => 'applying\u2026',
    StrapPageState.strapUnknown => 'strap says nothing',
    StrapPageState.mismatch => 'two truths',
    StrapPageState.uploadFailed =>
      failure == ApiFailureType.serverBusy ? serverBusy : 'safe on phone',
    StrapPageState.signedOut => pendingUpload ? 'safe on phone' : null,
    StrapPageState.statusUnavailable => 'no status',
    StrapPageState.spo2Error => 'read failed',
    StrapPageState.disconnected => outOfRange ? 'out of range' : null,
    StrapPageState.bluetoothOff => bluetoothOffNote,
    StrapPageState.permissionMissing => null,
    StrapPageState.connecting => 'finding strap',
    StrapPageState.syncing when kinds =>
      kind == null ? null : 'pulling ${kind.label.toLowerCase()}',
    StrapPageState.syncing => 'pulling $progress$percent',
    StrapPageState.preparing => 'warming up',
    StrapPageState.syncError => 'cloud said no',
    StrapPageState.keyRequired => 'key, then sync',
    StrapPageState.linkDropped => null,
    StrapPageState.uploadWaiting => 'safe on phone',
    StrapPageState.syncInterrupted ||
    StrapPageState.syncFailed ||
    StrapPageState.strapBusy => 'sync paused',
    StrapPageState.settingsFailed => 'read again',
  };

  /// The warning line under the hero's status row, when OpenPencil draws one.
  /// A reason the notice above already gives is not repeated here.
  static String? heroNote(StrapPageState state) => switch (state) {
    StrapPageState.linkDropped => triesAgain,
    StrapPageState.syncInterrupted => lastBatteryReading,
    StrapPageState.syncFailed => noNewExport,
    StrapPageState.settingsFailed => showingLastSettings,
    _ => null,
  };

  /// The line under `Strap unavailable`: the lock's own reason for the
  /// operation [heldBy] that refused the sync, or the strap's own workout when
  /// no operation did.
  static String busyLine(BandSessionOp? heldBy) => heldBy == null
      ? bandFailureMessage(BandFailure.workoutRunning)
      : blockedReason(BandSessionOp.sync, heldBy)!;

  /// `61% pulled`, the left side of the sync progress row.
  static String pulled(int pct) => '$pct$percent pulled';

  /// `\u2248 4 min`, the right side of the sync progress row.
  static String? eta(int? minutes) =>
      minutes == null ? null : '\u2248 $minutes min';

  /// `Cloud rejected · 41%` for the sync error banner.
  static String cloudRejectedAt(int? pct) =>
      pct == null ? cloudRejected : '$cloudRejected$separator$pct$percent';

  /// `Synced 12m ago`, or `No status` when the status read failed.
  static String syncLine(StrapPageState state, Duration? ago) =>
      state == StrapPageState.statusUnavailable ? noStatus : synced(ago);

  /// The label on the accent button under the hero.
  static String primary(StrapPageState state) => switch (state) {
    StrapPageState.readyNeverSynced => connect,
    StrapPageState.disconnected => reconnect,
    StrapPageState.bluetoothOff => turnOn,
    StrapPageState.permissionMissing => allow,
    StrapPageState.connecting => 'Connecting',
    StrapPageState.syncing => 'Syncing',
    StrapPageState.syncError || StrapPageState.linkDropped => retrySync,
    StrapPageState.keyRequired => addKey,
    StrapPageState.signedOut => signIn,
    StrapPageState.preparing => syncing,
    StrapPageState.syncInterrupted => reconnect,
    StrapPageState.syncFailed => retry,
    StrapPageState.settingsFailed => readAgain,
    StrapPageState.strapBusy => retrySync,
    StrapPageState.connected ||
    StrapPageState.batteryUnknown ||
    StrapPageState.uploadComplete ||
    StrapPageState.spo2Loading ||
    StrapPageState.applying ||
    StrapPageState.strapUnknown ||
    StrapPageState.mismatch ||
    StrapPageState.uploadFailed ||
    StrapPageState.uploadWaiting ||
    StrapPageState.statusUnavailable ||
    StrapPageState.spo2Error => syncNow,
  };

  /// The states where the last run failed outside the upload.
  static bool isSyncFailure(StrapPageState state) => switch (state) {
    StrapPageState.syncInterrupted ||
    StrapPageState.syncFailed ||
    StrapPageState.settingsFailed ||
    StrapPageState.strapBusy => true,
    _ => false,
  };

  /// The entry that opens the sync screen. OpenPencil names the details once a run
  /// has data to show, and the progress before the first one.
  static String syncEntry(StrapPageState state) => switch (state) {
    StrapPageState.connecting ||
    StrapPageState.disconnected ||
    StrapPageState.bluetoothOff ||
    StrapPageState.permissionMissing ||
    StrapPageState.readyNeverSynced ||
    StrapPageState.keyRequired => syncProgressEntry,
    _ => syncDetailsEntry,
  };

  /// `Alarms \u00b7 07:00 +2`: the first enabled alarm by time and the count of
  /// the others; `Not read yet` before a read, `Off` when none is enabled.
  static String alarmsSummary(StrapAlarmList? list) {
    if (list == null) return '$alarmsEntry$separator$notReadYet';
    final enabled = [
      for (final alarm in list.alarms)
        if (alarm.enabled) alarm,
    ]..sort((a, b) => (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute));
    if (enabled.isEmpty) return '$alarmsEntry$separator$off';
    final others = enabled.length - 1;
    final first = enabled.first.time;
    return '$alarmsEntry$separator$first${others == 0 ? '' : ' +$others'}';
  }

  /// The value beside the low-alert label: the app's choice, or why not.
  static String threshold(StrapThresholdValue value, int choice) =>
      switch (value) {
        StrapThresholdValue.chosen => '$choice$percent',
        StrapThresholdValue.notSet => notSet,
        StrapThresholdValue.unread => notReadYet,
        StrapThresholdValue.failed => dash,
      };

  /// The caption under the segment; null when OpenPencil draws no caption row.
  static String? healthCaption(
    StrapPageState state,
    StrapHealthCaption caption,
    int choice,
    int? reported, [
    String? error,
  ]) => switch (caption) {
    _ when state == StrapPageState.statusUnavailable => strapSettingsUnknown,
    StrapHealthCaption.neverRead => settingsNotReadYet,
    StrapHealthCaption.reading => null,
    StrapHealthCaption.applying => 'Applying $choice\u2026',
    StrapHealthCaption.agrees =>
      '$strapAgrees$separator${reported ?? choice}$percent',
    StrapHealthCaption.mismatch =>
      'You $choice${separator}strap ${reported ?? choice}',
    StrapHealthCaption.strapUnknown => strapReportsNothing,
    StrapHealthCaption.failed => error ?? couldNotReadSettings,
  };

  /// `HELIO ..A3F2`, from the saved name and the last four MAC digits.
  static String strapLabel(String? name, String? mac) {
    final hex = (mac ?? '')
        .replaceAll(':', '')
        .replaceAll('-', '')
        .replaceAll(' ', '')
        .toUpperCase();
    final suffix = hex.length >= 4 ? hex.substring(hex.length - 4) : hex;
    final shown = (name ?? '').trim();
    if (shown.isEmpty) return suffix.isEmpty ? dash : '..$suffix';
    return suffix.isEmpty ? shown : '$shown ..$suffix';
  }

  /// The toast under the settings card after an upload, with the reason when
  /// it is known.
  static String uploadToast(ApiFailureType? failure, {bool offline = false}) =>
      failure == ApiFailureType.serverBusy
      ? '$uploadFailed$separator$serverBusy'
      : offline
      ? '$uploadFailed$separator$noInternet'
      : uploadFailed;

  /// `12m ago`, `3h ago` or `2d ago`; null under a minute.
  static String? agoShort(Duration ago) {
    final minutes = ago.inMinutes;
    if (minutes < 1) return null;
    if (minutes < 60) return '${minutes}m ago';
    final hours = ago.inHours;
    if (hours < 24) return '${hours}h ago';
    return '${ago.inDays}d ago';
  }

  /// `Synced 12m ago`, `Synced 3h ago`, `Synced just now`, or `Never synced`.
  static String synced(Duration? ago) {
    if (ago == null) return neverSynced;
    final shown = agoShort(ago);
    return shown == null ? syncedJustNow : 'Synced $shown';
  }

  /// `Off`, `80`, `85`, `90`: the threshold segment labels.
  static String thresholdChoice(int value) =>
      value == 0 ? off : value.toString();
}
