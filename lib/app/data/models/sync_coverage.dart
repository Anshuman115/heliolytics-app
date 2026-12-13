import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

/// C3 coverage response. `lastIngestAt` is the only confirmed-sync timestamp.
///
/// `types` holds exactly the measured codes the server tracks. `cursors`
/// holds the next START of every part the server resumes from a cursor: the
/// raw-only types, the channel job parts and 0x46 (a measured key whose
/// `types` value is always null).
class SyncCoverage {
  const SyncCoverage({
    required this.hasData,
    required this.types,
    this.cursors = const {},
    this.lastIngestAt,
    this.dataThrough,
  });

  /// Every measured type code the server reports, in fetch order.
  static final List<String> measuredTypeCodes = List.unmodifiable(
    productionRecordTypes.where((type) => type.isMeasured).map((t) => t.key),
  );

  /// The measured type whose progress is only in [cursors].
  static final String cursorOnlyMeasuredCode = strapRecordKey(0x46);

  final bool hasData;
  final DateTime? lastIngestAt;

  /// Display-only overall watermark. Never a per-type fetch cursor.
  final DateTime? dataThrough;

  /// Coverage mark of every measured type; null when the server holds none.
  final Map<String, DateTime?> types;

  /// Next START by part key (`0x26`, `0x46`, `ch0049_08`, ...). Absent when
  /// the server sent none.
  final Map<String, DateTime> cursors;

  /// The mark a fetch of [key] resumes from: [types] for a measured type,
  /// [cursors] for 0x46, raw-only types and channel job parts.
  DateTime? markFor(String key) =>
      measuredTypeCodes.contains(key) && key != cursorOnlyMeasuredCode
      ? types[key]
      : cursors[key];

  factory SyncCoverage.fromJson(Map<String, dynamic> j) {
    final hasData = j['hasData'];
    if (hasData is! bool) {
      throw const ProtocolException('Coverage response has no hasData flag');
    }
    final rawTypes = j['types'];
    if (rawTypes is! Map) {
      throw const ProtocolException('Coverage response has no types map');
    }
    final measured = measuredTypeCodes;
    final missing = measured.where((code) => !rawTypes.containsKey(code));
    if (missing.isNotEmpty) {
      throw ProtocolException(
        'Coverage response has no types for ${missing.join(' ')}',
      );
    }
    // A key the app does not know is ignored, so a later server change does
    // not break every sync.
    final types = <String, DateTime?>{
      for (final code in measured) code: _timestamp(rawTypes[code], code),
    };
    return SyncCoverage(
      hasData: hasData,
      types: types,
      cursors: _cursors(j['cursors']),
      lastIngestAt: _timestamp(j['lastIngestAt'], 'lastIngestAt'),
      dataThrough: _timestamp(j['dataThrough'], 'dataThrough'),
    );
  }
}

Map<String, DateTime> _cursors(Object? raw) {
  if (raw == null) return const {};
  if (raw is! Map) {
    throw const ProtocolException('Coverage cursors is not an object');
  }
  return {
    for (final entry in raw.entries)
      entry.key.toString(): _rfc3339(entry.value, 'cursor ${entry.key}'),
  };
}

DateTime? _timestamp(Object? raw, String field) =>
    raw == null ? null : _rfc3339(raw, field);

final RegExp _rfc3339Pattern = RegExp(
  r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$',
);

DateTime _rfc3339(Object? raw, String field) {
  if (raw is! String || !_rfc3339Pattern.hasMatch(raw)) {
    throw ProtocolException('Coverage $field is not an RFC 3339 timestamp');
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw ProtocolException('Coverage $field is not an RFC 3339 timestamp');
  }
  return parsed.toUtc();
}
