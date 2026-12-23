enum BandLinkState { disconnected, connecting, connected, error }

/// Where a connection attempt has got to; setup draws one frame per phase.
enum BandConnectPhase {
  /// The first attempt is opening the Bluetooth link.
  connecting,

  /// The link is open and the strap is checking the auth key.
  authenticating,

  /// The strap was not reached, so the one retry is opening the link.
  retrying,
}

/// Why a connection attempt or an established link failed.
enum BandFailure {
  /// No strap or auth key is saved.
  notPaired,

  /// The saved strap address is not a valid Bluetooth address.
  invalidAddress,

  /// Bluetooth is off.
  bluetoothOff,

  /// The Nearby devices permission is missing.
  permissionMissing,

  /// The strap rejected the auth key (auth reply status 0x25, 0x26, 0x23, 0x07,
  /// 0x08, 0x41 or 0x81).
  keyRejected,

  /// A workout is running on the strap (auth reply status 0x05).
  workoutRunning,

  /// The strap could not be reached: connect failed, handshake timed out, or
  /// the link dropped during setup.
  unreachable,

  /// The strap answered, but not as the protocol expects.
  protocol,

  /// An established link dropped without an explicit disconnect.
  linkLost,

  /// The attempt was cancelled by a disconnect, pause, dispose or new pairing.
  interrupted,
}

enum BandSessionOp {
  none,
  sync,
  liveHr,
  motorProof,
  bandAlerts,
  strapConfig,
  alarms,
  dump,
  restart,
  wearCheck;

  /// Live HR runs beside band alerts and the short operations without taking
  /// the lock: [BandSessionSnapshot.liveHr] shows it.
  ///
  /// Band alerts keep the strap connected for the whole session, so a short
  /// operation (test vibration, wear query, health settings, alarms, restart)
  /// uses their link while [holder] is band alerts; the session service gives
  /// those operations the link one at a time. A restart also uses the link of
  /// a running sync, which the restart ends.
  bool canShareLinkHeldBy(BandSessionOp holder) =>
      (holder == bandAlerts &&
          (this == motorProof ||
              this == wearCheck ||
              this == strapConfig ||
              this == alarms ||
              this == restart)) ||
      (this == restart && holder == sync);
}

/// User-facing text for each failure.
String bandFailureMessage(BandFailure failure) => switch (failure) {
  BandFailure.notPaired => 'No strap paired',
  BandFailure.invalidAddress =>
    'The saved strap address is not valid. Pair the strap again.',
  BandFailure.bluetoothOff =>
    'Bluetooth is off. Turn it on to connect to your strap.',
  BandFailure.permissionMissing =>
    'Allow Nearby devices for Heliolytics in Android settings, then retry.',
  BandFailure.keyRejected =>
    'The strap rejected the auth key. Enter the key again.',
  BandFailure.workoutRunning => 'Stop the workout on the strap, then retry.',
  BandFailure.unreachable =>
    'Could not connect. Close the Zepp app if it is open, then retry.',
  BandFailure.protocol =>
    'The strap did not answer as expected. Retry, or pair again if it keeps failing.',
  BandFailure.linkLost => 'Strap disconnected. Open the app to reconnect.',
  BandFailure.interrupted => 'Strap connection was interrupted. Retry.',
};

class BandSessionSnapshot {
  final BandLinkState linkState;
  final BandSessionOp activeOp;

  /// True while live HR uses the link, whoever holds [activeOp].
  final bool liveHr;
  final String? errorMessage;

  /// Why the link is in error; null after an explicit disconnect.
  final BandFailure? failure;

  const BandSessionSnapshot({
    this.linkState = BandLinkState.disconnected,
    this.activeOp = BandSessionOp.none,
    this.liveHr = false,
    this.errorMessage,
    this.failure,
  });

  bool get isConnected => linkState == BandLinkState.connected;
  bool get isConnecting => linkState == BandLinkState.connecting;

  BandSessionSnapshot copyWith({
    BandLinkState? linkState,
    BandSessionOp? activeOp,
    bool? liveHr,
    String? errorMessage,
    BandFailure? failure,
    bool clearError = false,
  }) => BandSessionSnapshot(
    linkState: linkState ?? this.linkState,
    activeOp: activeOp ?? this.activeOp,
    liveHr: liveHr ?? this.liveHr,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    failure: clearError ? null : (failure ?? this.failure),
  );
}
