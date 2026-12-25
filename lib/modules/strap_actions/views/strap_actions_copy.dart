import 'package:heliolytics/modules/strap/views/strap_copy.dart';

/// The words the Strap actions page puts around its numbers.
abstract final class StrapActionsCopy {
  static const String title = 'Manage strap';
  static const String manageCaps = 'MANAGE';

  static const String connected = 'Connected';
  static const String reconnecting = 'Reconnecting';
  static const String disconnected = 'Disconnected';
  static const String restarting = 'Restarting';

  static const String backgroundLink = 'Background link';
  static const String linkedOn = 'Linked \u00b7 stays on when closed';
  static const String linkedWaiting = 'Linked \u00b7 waiting for strap';
  static const String linkedPaused = 'Linked \u00b7 paused';
  static const String notLinked = 'Not linked';
  static const String declined = 'Declined';
  static const String notAvailable = 'Not available on this phone';
  static const String staysLinked = 'Stays linked when the app closes.';
  static const String linkStrap = 'Link strap';
  static const String batterySettings = 'Battery settings';

  static const String disconnect = 'Disconnect';
  static const String disconnectSub = 'Pause sync for now';
  static const String restart = 'Restart';
  static const String restartStrap = 'Restart strap';
  static const String forget = 'Forget';
  static const String forgetStrap = 'Forget this strap';
  static const String forgetSub = 'Removes its key from this phone';
  static const String forgetKeeps = 'Forget keeps your health data.';

  static const String connectFailed = "Couldn't connect";
  static const String disconnectFailed = "Couldn't disconnect";
  static const String forgetFailed = "Couldn't forget strap";
  static const String linkFailed = "Couldn't change the link";
  static const String connectFirst = 'Connect the strap first';
  static const String restartUnread = "Couldn't check this strap";

  static const String cancel = 'Cancel';
  static const String connect = 'Connect';

  static const String disconnectTitle = 'Disconnect strap?';
  static const String disconnectBody = 'Sync pauses until you reconnect.';
  static const String restartTitle = 'Restart strap?';
  static const String restartBody =
      'A running sync stops. The strap reconnects by itself.';
  static const String restartNotSupported = 'Not supported by this strap';
  static const String restartUnknownToast = 'Restart outcome unknown';
  static const String refresh = 'Refresh';
  static const String forgetTitle = 'Forget this strap?';
  static const String forgetBody =
      'Its key leaves this phone. Your health data stays.';

  static const String outOfRange = 'Strap out of range';
  static const String moveClose = 'Move close, then connect.';
  static const String paused = 'Sync is paused';
  static const String connectToResume = 'Connect to start it again.';

  static const String restartingToast = 'Restarting the strap';
  static const String restartFailedToast = "Couldn't restart strap";
  static const String unsupportedToast = "Phone can't keep the link";

  static const String separator = ' \u00b7 ';

  /// `Synced 12m ago \u00b7 84%`; the battery part is left out while unknown.
  static String syncedLine(Duration? ago, int? battery) {
    final synced = StrapCopy.synced(ago);
    return battery == null
        ? synced
        : '$synced$separator$battery${StrapCopy.percent}';
  }

  /// `Last synced 2d ago`; null while the strap never synced.
  static String? lastSynced(Duration? ago) {
    if (ago == null) return null;
    return 'Last synced ${StrapCopy.agoShort(ago) ?? 'just now'}';
  }
}
