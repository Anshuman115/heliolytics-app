enum BandLinkState { disconnected, connecting, connected, error }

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

  /// The strap rejected the auth key (session reply 0x25).
  keyRejected,

  /// The strap must be bound in the Zepp app again (status 0x41 or 0x81).
  bindingRequired,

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
  dump;

  /// Band alerts keep the strap connected for the whole session, so a test
  /// vibration may use the link while [holder] is band alerts.
  bool canShareLinkHeldBy(BandSessionOp holder) =>
      this == motorProof && holder == bandAlerts;
}

class BandSessionSnapshot {
  final BandLinkState linkState;
  final BandSessionOp activeOp;
  final String? errorMessage;

  const BandSessionSnapshot({
    this.linkState = BandLinkState.disconnected,
    this.activeOp = BandSessionOp.none,
    this.errorMessage,
  });

  bool get isConnected => linkState == BandLinkState.connected;
  bool get isConnecting => linkState == BandLinkState.connecting;

  BandSessionSnapshot copyWith({
    BandLinkState? linkState,
    BandSessionOp? activeOp,
    String? errorMessage,
    bool clearError = false,
  }) => BandSessionSnapshot(
    linkState: linkState ?? this.linkState,
    activeOp: activeOp ?? this.activeOp,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}
