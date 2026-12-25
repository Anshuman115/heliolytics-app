import 'dart:convert';
import 'dart:typed_data';

/// One strap reply kept with the upload (backend ticket 06): its kind, when it
/// was received and its bytes. A query that got no reply keeps an entry with no
/// bytes.
class ProbeEntry {
  const ProbeEntry({
    required this.kind,
    required this.receivedAt,
    required this.bytes,
    this.endpoint,
  });

  final String kind;
  final DateTime receivedAt;
  final Uint8List bytes;

  /// Set only for a message on an endpoint the app does not decode.
  final int? endpoint;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'receivedAt': receivedAt.toUtc().toIso8601String(),
    'hex': [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join(),
    if (endpoint != null) 'endpoint': endpoint,
  };
}

/// The `probe_raw.bin` part: a UTF-8 JSON array in receipt order.
Uint8List encodeProbePart(List<ProbeEntry> entries) => Uint8List.fromList(
  utf8.encode(jsonEncode([for (final e in entries) e.toJson()])),
);

/// Reads back a `probe_raw.bin` part. Throws [FormatException] when the bytes
/// are not the array [encodeProbePart] writes.
List<ProbeEntry> decodeProbePart(Uint8List part) {
  final raw = jsonDecode(utf8.decode(part));
  if (raw is! List) {
    throw const FormatException('probe part is not a JSON array');
  }
  return [for (final entry in raw) _probeEntryFromJson(entry)];
}

ProbeEntry _probeEntryFromJson(Object? raw) {
  if (raw is! Map) {
    throw const FormatException('probe entry is not an object');
  }
  final kind = raw['kind'];
  final received = raw['receivedAt'];
  final hex = raw['hex'];
  final endpoint = raw['endpoint'];
  if (kind is! String) throw const FormatException('probe entry has no kind');
  final receivedAt = received is String ? DateTime.tryParse(received) : null;
  if (receivedAt == null) {
    throw const FormatException('probe entry has no receivedAt');
  }
  if (hex is! String || hex.length.isOdd) {
    throw const FormatException('probe entry has no hex bytes');
  }
  if (endpoint != null && endpoint is! int) {
    throw const FormatException('probe entry has a bad endpoint');
  }
  final bytes = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < bytes.length; i++) {
    final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    if (byte == null) {
      throw const FormatException('probe entry has bad hex bytes');
    }
    bytes[i] = byte;
  }
  return ProbeEntry(
    kind: kind,
    receivedAt: receivedAt.toUtc(),
    bytes: bytes,
    endpoint: endpoint as int?,
  );
}

/// Probe kinds the app produces.
abstract final class ProbeKind {
  static const featureBlob = 'feature_blob';
  static const historyVersion = 'history_version';
  static const endpointList = 'endpoint_list';
  static const clockWrite = 'clock_write';
  static const battery = 'battery';
  static const connectionSize = 'connection_size';
  static const liveActivity = 'live_activity';
  static const authInfo = 'auth_info';
  static const sportList = 'sport_list';
  static const paiVersion = 'pai_version';
  static const readinessVersion = 'readiness_version';
  static const sleepVersion = 'sleep_version';

  /// The bytes written to switch AF monitoring, after the strap accepted them.
  static const afMonitoringWrite = 'af_monitoring_write';

  /// The same bytes when the write failed or the characteristic was missing.
  static const afMonitoringWriteFailed = 'af_monitoring_write_failed';
}

/// Endpoints the app does not decode yet, with the kind their messages are
/// kept under (decoding is ticket 133).
const Map<int, String> probeEndpointKinds = {
  0x0029: ProbeKind.battery,
  0x0015: ProbeKind.connectionSize,
  0x0016: ProbeKind.liveActivity,
  0x0082: ProbeKind.authInfo,
  0x004d: ProbeKind.sportList,
};
