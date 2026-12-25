/// The alerts the strap pushes, in wire order: type 1 is [highHeartRate].
enum StrapHealthEventType {
  highHeartRate,
  lowHeartRate,
  highStress,
  lowOxygen,
  irregularRhythm;

  int get code => index + 1;

  static StrapHealthEventType? fromCode(int code) =>
      code >= 1 && code <= values.length ? values[code - 1] : null;
}

class StrapHealthEvent {
  const StrapHealthEvent({
    required this.timestamp,
    required this.type,
    required this.value,
    required this.receivedAt,
  });

  static const int _earliestPlausibleSeconds = 1577836800; // 2020-01-01 UTC
  static const Duration _clockSlack = Duration(days: 1);

  /// As the strap sent it; its unit is not yet confirmed on a real strap.
  final int timestamp;
  final StrapHealthEventType type;

  /// Bpm, stress value or percent by [type]. For irregular rhythm it only
  /// marks the event and is never shown.
  final int value;

  /// UTC.
  final DateTime receivedAt;

  /// When the event happened: [timestamp] read as epoch seconds, or
  /// [receivedAt] when that is not a plausible time.
  DateTime get time {
    final latest = receivedAt.add(_clockSlack).millisecondsSinceEpoch ~/ 1000;
    if (timestamp < _earliestPlausibleSeconds || timestamp > latest) {
      return receivedAt;
    }
    return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000, isUtc: true);
  }

  bool sameKey(StrapHealthEvent other) =>
      timestamp == other.timestamp && type == other.type;

  List<int> toJson() => [
    timestamp,
    type.code,
    value,
    receivedAt.millisecondsSinceEpoch,
  ];

  static StrapHealthEvent? fromJson(Object? json) {
    if (json case [
      final int timestamp,
      final int code,
      final int value,
      final int received,
    ]) {
      final type = StrapHealthEventType.fromCode(code);
      if (type == null) return null;
      return StrapHealthEvent(
        timestamp: timestamp,
        type: type,
        value: value,
        receivedAt: DateTime.fromMillisecondsSinceEpoch(received, isUtc: true),
      );
    }
    return null;
  }
}
