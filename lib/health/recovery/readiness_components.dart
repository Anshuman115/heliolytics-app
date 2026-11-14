/// Readiness status reported by the backend for a day.
enum ReadinessStatus {
  scored,
  calibrating,
  noBaseline,
  noData;

  static ReadinessStatus? parse(Object? raw) => switch (raw) {
    'scored' => scored,
    'calibrating' => calibrating,
    'no_baseline' => noBaseline,
    'no_data' => noData,
    _ => null,
  };

  String get wire => switch (this) {
    ReadinessStatus.scored => 'scored',
    ReadinessStatus.calibrating => 'calibrating',
    ReadinessStatus.noBaseline => 'no_baseline',
    ReadinessStatus.noData => 'no_data',
  };
}

/// Display band for a stored readiness score.
enum ReadinessBand {
  good,
  fair,
  low;

  static ReadinessBand? parse(Object? raw) => switch (raw) {
    'good' => good,
    'fair' => fair,
    'low' => low,
    _ => null,
  };
}

/// Readiness explanation. The client never computes a score.
class ReadinessComponents {
  const ReadinessComponents({
    required this.status,
    required this.baselineNights,
    this.flags = const [],
  });

  final ReadinessStatus status;
  final int baselineNights;
  final List<String> flags;

  factory ReadinessComponents.fromJson(Map<String, dynamic> j) {
    final status = ReadinessStatus.parse(j['status']);
    if (status == null) {
      throw FormatException('Unknown readiness status: ${j['status']}');
    }
    final baseline = j['baselineNights'];
    if (baseline is! num) {
      throw const FormatException('ReadinessComponents needs baselineNights');
    }
    final rawFlags = j['flags'];
    if (rawFlags is! List) {
      throw const FormatException('ReadinessComponents needs flags');
    }
    return ReadinessComponents(
      status: status,
      baselineNights: baseline.toInt(),
      flags: rawFlags.map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status.wire,
    'baselineNights': baselineNights,
    'flags': flags,
  };
}

