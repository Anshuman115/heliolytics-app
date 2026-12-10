/// One fetched strap session. The ingest encoder builds the uploaded
/// `session.json` from it.
class Session {
  final String sessionId;
  final DateTime startedAt;
  final DateTime endedAt;
  final String? deviceMac;
  final int? batteryPercent;

  const Session({
    required this.sessionId,
    required this.startedAt,
    required this.endedAt,
    this.deviceMac,
    this.batteryPercent,
  });
}
