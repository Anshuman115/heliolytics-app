enum SessionState { noAuthKey, idle, connecting, fetching, connected, error }

class SessionSnapshot {
  const SessionSnapshot(this.state) : errorMessage = null;

  const SessionSnapshot.error(String message)
    : state = SessionState.error,
      errorMessage = message;

  final SessionState state;

  /// Set only while [state] is [SessionState.error].
  final String? errorMessage;

  /// A sync run is using the strap.
  bool get isSyncing =>
      state == SessionState.connecting || state == SessionState.fetching;

  // Start in `idle`, not `noAuthKey`: the auth-key check is async, and seeding
  // `noAuthKey` made the router flash the auth screen for ~1s on every cold
  // start before storage was read. The orchestrator sets the real state once
  // known.
  static const initial = SessionSnapshot(SessionState.idle);
}
