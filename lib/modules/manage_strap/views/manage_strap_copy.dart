import 'package:heliolytics/data/models/strap_firmware.dart';
import 'package:heliolytics/modules/manage_strap/controllers/manage_strap_controller.dart';

/// The words the Manage strap page puts around its values. Every line here is
/// text OpenPencil draws as fixed copy; values come from the controller.
abstract final class ManageStrapCopy {
  static const String close = 'Close';
  static const String moveClose = 'Move close, then connect.';
  static const String connecting = 'Connecting…';
  static const String pairing = 'Pairing…';
  static const String pairFailed = "Couldn't pair. Try again.";
  static const String noStraps = 'No straps found.';
  static const String scanDone = 'Scan finished.';
  static const String scanAgain = 'Scan again';
  static const String forgetting = 'Forgetting…';
  static const String forgetFailed = "Couldn't forget the strap. Try again.";
  static String scanFailed(Object error) => error is StateError
      ? "Couldn't scan. ${error.message}."
      : "Couldn't scan. Check Bluetooth and Nearby devices.";
  static const String title = 'Manage strap';
  static const String yourStrap = 'YOUR STRAP';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';

  static const String connected = 'Connected';
  static const String notConnected = 'Not connected';

  static const String name = 'Name';
  static const String address = 'Address';
  static const String firmwareRow = 'Firmware';
  static const String check = 'Check';
  static const String pairAnother = 'Pair another';
  static const String forget = 'Forget';

  static const String firmwareCaps = 'FIRMWARE';
  static const String installingCaps = 'INSTALLING';
  static const String updatedCaps = 'UPDATED';
  static const String latest = 'Latest';
  static const String newPill = 'New';
  static const String upToDate = 'Up to date';
  static const String checkAgain = 'Check again';
  static const String checkingTitle = 'Checking for updates';
  static const String updateNow = 'Update now';
  static const String later = 'Later';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';
  static const String scan = 'Scan';
  static const String checkNow = 'Check now';
  static const String checkPaused = 'Check paused';
  static const String strapWorksAsBefore = 'Strap works as before';
  static const String dontCloseApp = "Don't close the app";
  static const String restartedJustNow = 'Restarted just now';
  static const String firmwareUpdated = 'Firmware updated';
  static const String renamed = 'Renamed';

  static const String needBattery = 'Battery 30%+';
  static const String needStrapClose = 'Strap close';
  static const String needInternet = 'Internet';
  static const String near = 'Near';
  static const String notFound = 'Not found';
  static const String on = 'On';
  static const String off = 'Off';

  static const String stepDownload = 'Download';
  static const String stepInstall = 'Install';
  static const String stepRestart = 'Restart';
  static const String next = 'Next';

  static const String chargeToUpdate = 'Charge to update';
  static const String updateFailed = 'Update failed';
  static const String offlineTitle = "You're offline";
  static const String cantCheck = "Can't check for updates";
  static const String strapNotConnected = 'Strap not connected';
  static const String updatesNeedNearby = 'Updates need it nearby';

  static const String renameTitle = 'Rename strap';
  static const String renameHint = 'Only you see this name';
  static const String renameSavingHint = 'Saving to your account';
  static const String renameFailedLine = "Couldn't save. Try again.";
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving';

  static const String forgetTitle = 'Forget strap?';
  static const String keyLeaves = 'Key leaves this phone';
  static const String healthStays = 'Health data stays';
  static const String zeppStays = 'Zepp link stays';

  static const String pairTitle = 'Pair another';
  static const String lookingNearby = 'Looking nearby';
  static const String pair = 'Pair';
  static const String stopScanning = 'Stop scanning';

  static const String noteNothingNew = 'nothing new';
  static const String noteFreshFirmware = 'fresh firmware';
  static const String noteChargeFirst = 'charge first';
  static const String noteOneMoment = 'one moment';
  static const String noteKeepItClose = 'keep it close';
  static const String noteStrapIsFine = 'strap is fine';
  static const String noteOffline = 'offline';
  static const String noteOutOfRange = 'out of range';

  /// `Helio strap ..A3F2`: the saved name with the address tail, or just the
  /// tail when the strap has no name.
  static String nameWithId(String? name, String id) {
    final shown = (name ?? '').trim();
    if (shown.isEmpty) return id;
    return id.isEmpty ? shown : '$shown $id';
  }

  /// `12m ago`, `3h ago`, `2d ago` or `just now`.
  static String ago(Duration since) {
    if (since.inMinutes < 1) return 'just now';
    if (since.inMinutes < 60) return '${since.inMinutes}m ago';
    if (since.inHours < 24) return '${since.inHours}h ago';
    return '${since.inDays}d ago';
  }

  /// `Synced 12m ago`.
  static String syncedAgo(Duration since) => 'Synced ${ago(since)}';

  /// `Seen 2h ago`.
  static String seenAgo(Duration since) => 'Seen ${ago(since)}';

  /// `Battery 15%`, or null when the level is unknown.
  static String? batteryLine(int? level) =>
      level == null ? null : 'Battery $level%';

  /// `v2.1.8 \u00b7 checked just now`.
  static String checkedLine(String? version, Duration since) =>
      '${version ?? dash}${separator}checked ${ago(since)}';

  /// `Last checked yesterday`, `Last checked 3 days ago`,
  /// `Last checked 5h ago`.
  static String lastChecked(Duration since) {
    if (since.inDays == 1) return 'Last checked yesterday';
    if (since.inDays >= 2) return 'Last checked ${since.inDays} days ago';
    return 'Last checked ${ago(since)}';
  }

  /// `3.4 MB` from a byte count; null without one.
  static String? size(int? bytes) {
    if (bytes == null) return null;
    return '${(bytes / 1000000).toStringAsFixed(1)} MB';
  }

  /// `about 4 min`.
  static String? duration(int? minutes) =>
      minutes == null ? null : 'about $minutes min';

  /// `3.4 MB \u00b7 about 4 min \u00b7 Better sleep detection`; the parts
  /// the firmware does not give are left out. [withTime] adds the install time.
  static String offerLine(StrapFirmware? firmware, {required bool withTime}) {
    final parts = <String>[
      ?size(firmware?.downloadBytes),
      if (withTime) ?duration(firmware?.installMinutes),
      ?firmware?.releaseNote,
    ];
    return parts.join(separator);
  }

  /// `Needs 30% \u00b7 now 15%`.
  static String needsLine(int? level) => level == null
      ? 'Needs ${ManageStrapController.updateMinLevel}%'
      : 'Needs ${ManageStrapController.updateMinLevel}%${separator}now $level%';

  /// `Link dropped \u00b7 58%`; the parts the firmware does not give are left
  /// out.
  static String failedLine(StrapFirmware? firmware) => [
    ?firmware?.error,
    if (firmware?.installPct != null) '${firmware!.installPct}%',
  ].join(separator);

  /// `Still on v2.1.8`.
  static String stillOn(String? version) => 'Still on ${version ?? dash}';

  /// `Near \u00b7 -52 dBm` or `Far \u00b7 -81 dBm`.
  static String signal({required bool near, required int rssi}) =>
      '${near ? 'Near' : 'Far'}$separator$rssi dBm';

  /// `Replaces ..A3F2`.
  static String replaces(String id) => 'Replaces $id';

  /// `5/24`.
  static String counter(int length) =>
      '$length/${ManageStrapController.renameMaxLength}';

  /// The hand-written footer line of a firmware state; null for states that
  /// draw none.
  static String? note(ManageStrapState state) => switch (state) {
    ManageStrapState.upToDate => noteNothingNew,
    ManageStrapState.updateAvailable => noteFreshFirmware,
    ManageStrapState.chargeFirst => noteChargeFirst,
    ManageStrapState.firmwareChecking => noteOneMoment,
    ManageStrapState.installing => noteKeepItClose,
    ManageStrapState.failed => noteStrapIsFine,
    ManageStrapState.offline => noteOffline,
    ManageStrapState.strapAway => noteOutOfRange,
    _ => null,
  };
}
