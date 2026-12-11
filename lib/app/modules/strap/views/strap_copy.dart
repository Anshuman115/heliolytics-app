import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';

/// The words the Strap screen puts around its numbers.
abstract final class StrapCopy {
  static const String title = 'Strap';
  static const String separator = ' \u00b7 ';
  static const String dash = '\u2014';
  static const String percent = '%';

  static const String battery = 'BATTERY';
  static const String batteryEntry = 'Battery';
  static const String wearEntry = 'Wear';
  static const String queueEntry = 'Queue';
  static const String manageEntry = 'Manage';
  static const String alarmsEntry = 'Alarms';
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
  static const String findDevice = 'Find device';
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
  static const String outOfRange = 'Out of range';

  static const String neverSynced = 'Never synced';
  static const String syncedJustNow = 'Synced just now';

  static const String reReads = 'Read again re-reads strap settings.';

  /// The status line inside the battery hero.
  static String status(StrapPageState state, {int progress = 0}) =>
      switch (state) {
        StrapPageState.readyNeverSynced => 'Ready to connect',
        StrapPageState.disconnected => 'Disconnected',
        StrapPageState.connecting => 'Connecting',
        StrapPageState.syncing => 'Syncing $progress$percent',
        StrapPageState.syncError => 'Sync error',
        StrapPageState.statusUnavailable => 'Sync unknown',
        StrapPageState.keyRequired => 'Key needed',
        StrapPageState.connected ||
        StrapPageState.batteryUnknown ||
        StrapPageState.uploadComplete ||
        StrapPageState.spo2Loading ||
        StrapPageState.applying ||
        StrapPageState.strapUnknown ||
        StrapPageState.mismatch ||
        StrapPageState.uploadFailed ||
        StrapPageState.spo2Error => 'Connected',
      };

  /// The hand note for [state]; syncing counts the pulled per cent.
  static String note(StrapPageState state, {int progress = 0}) =>
      switch (state) {
        StrapPageState.connected => 'in range',
        StrapPageState.readyNeverSynced => 'first sync?',
        StrapPageState.batteryUnknown => 'battery not reported',
        StrapPageState.uploadComplete => 'all uploaded',
        StrapPageState.spo2Loading => 'reading settings',
        StrapPageState.applying => 'applying\u2026',
        StrapPageState.strapUnknown => 'strap says nothing',
        StrapPageState.mismatch => 'two truths',
        StrapPageState.uploadFailed => 'server busy',
        StrapPageState.statusUnavailable => 'no status',
        StrapPageState.spo2Error => 'read failed',
        StrapPageState.disconnected => 'out of range',
        StrapPageState.connecting => 'finding strap',
        StrapPageState.syncing => 'pulling $progress$percent',
        StrapPageState.syncError => 'cloud said no',
        StrapPageState.keyRequired => 'key, then sync',
      };

  /// The label on the accent button under the hero.
  static String primary(StrapPageState state) => switch (state) {
    StrapPageState.readyNeverSynced => connect,
    StrapPageState.disconnected => reconnect,
    StrapPageState.connecting => 'Connecting',
    StrapPageState.syncing => 'Syncing',
    StrapPageState.syncError => 'Retry sync',
    StrapPageState.keyRequired => 'Add key',
    StrapPageState.connected ||
    StrapPageState.batteryUnknown ||
    StrapPageState.uploadComplete ||
    StrapPageState.spo2Loading ||
    StrapPageState.applying ||
    StrapPageState.strapUnknown ||
    StrapPageState.mismatch ||
    StrapPageState.uploadFailed ||
    StrapPageState.statusUnavailable ||
    StrapPageState.spo2Error => syncNow,
  };

  /// The entry that opens the sync screen; connected frames name the details.
  static String syncEntry(StrapPageState state) =>
      state == StrapPageState.connected || state == StrapPageState.syncing
      ? syncDetailsEntry
      : syncProgressEntry;

  /// The value beside the low-alert label: the app's choice, or why not.
  static String threshold(StrapThresholdValue value, int choice) =>
      switch (value) {
        StrapThresholdValue.chosen => '$choice$percent',
        StrapThresholdValue.notSet => notSet,
        StrapThresholdValue.failed => dash,
      };

  /// The caption under the segment; null when Pen draws no caption row.
  static String? healthCaption(
    StrapHealthCaption caption,
    int choice,
    int? reported,
  ) => switch (caption) {
    StrapHealthCaption.neverRead => settingsNotReadYet,
    StrapHealthCaption.reading => null,
    StrapHealthCaption.applying => 'Applying $choice\u2026',
    StrapHealthCaption.agrees =>
      '$strapAgrees$separator${reported ?? choice}$percent',
    StrapHealthCaption.mismatch =>
      'You $choice${separator}strap ${reported ?? choice}',
    StrapHealthCaption.strapUnknown => strapReportsNothing,
    StrapHealthCaption.failed => couldNotReadSettings,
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

  /// `Synced 12m ago`, `Synced 3h ago`, `Synced just now`, or `Never synced`.
  static String synced(Duration? ago) {
    if (ago == null) return neverSynced;
    final minutes = ago.inMinutes;
    if (minutes < 1) return syncedJustNow;
    if (minutes < 60) return 'Synced ${minutes}m ago';
    final hours = ago.inHours;
    if (hours < 24) return 'Synced ${hours}h ago';
    return 'Synced ${ago.inDays}d ago';
  }

  /// `Off`, `80`, `85`, `90`: the threshold segment labels.
  static String thresholdChoice(int value) =>
      value == 0 ? off : value.toString();
}
