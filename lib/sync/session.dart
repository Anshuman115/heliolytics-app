/// One fetched strap session. `session.json` on disk holds this record; the
/// uploaded session part is built from it by the ingest encoder.
class Session {
  final String sessionId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? deviceMac;
  final int? batteryPercent;

  const Session({
    required this.sessionId,
    required this.startedAt,
    this.endedAt,
    this.deviceMac,
    this.batteryPercent,
  });

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'startedAt': startedAt.toIso8601String(),
    if (endedAt != null) 'endedAt': endedAt!.toIso8601String(),
    if (deviceMac != null) 'deviceMac': deviceMac,
    if (batteryPercent != null) 'batteryPercent': batteryPercent,
  };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
    sessionId: j['sessionId'] as String,
    startedAt: DateTime.parse(j['startedAt'] as String),
    endedAt: j['endedAt'] != null
        ? DateTime.parse(j['endedAt'] as String)
        : null,
    deviceMac: j['deviceMac'] as String?,
    batteryPercent: (j['batteryPercent'] as num?)?.toInt(),
  );
}
