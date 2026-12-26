/// Words of the setup steps that name a problem or what to do about it.
abstract final class SetupCopy {
  static const String permissionAsk = 'Android shows its own dialog.';
  static const String permissionAskFailedTitle = "Couldn't ask Android";
  static const String permissionAskFailed = 'Tap Allow to try again.';

  static const String connectFailedTitle = 'Connection failed';
  static const String keyRejectedTitle = 'Key rejected';
  static const String keyRejected = 'The strap refused this key.';
  static const String enterKeyAgain = 'Enter key again';

  /// Spoken after a step's name for the mark beside it.
  static const String stepDone = 'done';
  static const String stepInProgress = 'in progress';
  static const String stepFailed = 'failed';
  static const String stepNotStarted = 'not started';
  static const String stepNotFinished = 'not finished';

  static const String nearbyDevices = 'Nearby devices';
  static const String noDevices = 'None';
  static const String noStrap = 'No strap';

  static const String interruptedNext = 'Reconnect to continue syncing.';
  static const String interruptedAgainTitle = 'The sync stopped again';
  static const String interruptedAgain =
      'Keep the strap close, then tap Reconnect.';
}
