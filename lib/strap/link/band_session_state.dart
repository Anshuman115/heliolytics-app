enum BandLinkState { disconnected, connecting, connected, error }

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
