import 'package:heliolytics/app/core/errors/protocol_exception.dart';

/// Final per-type outcome of an accepted C2 upload.
enum IngestStatus {
  accepted,
  partial,
  rawOnly;

  static IngestStatus? parse(Object? raw) => switch (raw) {
    'accepted' => accepted,
    'partial' => partial,
    'raw_only' => rawOnly,
    _ => null,
  };

  String get wire => switch (this) {
    IngestStatus.accepted => 'accepted',
    IngestStatus.partial => 'partial',
    IngestStatus.rawOnly => 'raw_only',
  };
}

/// A per-type warning that starts with this marks a structural rejection: the
/// server stored nothing for the type and moved no mark for it.
const String typeRejectedWarning = 'type_rejected';

/// A 0x06 warning for detail pages the server linked to no workout.
const String unmatchedWorkoutDetailWarning = 'unmatched_workout_detail';

/// The workout summary and detail types share one mark; they are kept or
/// withheld together.
const Set<String> workoutPairCodes = {'0x05', '0x06'};

/// One `types[code]` entry from the C2 response.
class IngestTypeResult {
  const IngestTypeResult({
    required this.code,
    required this.status,
    required this.dropped,
    this.rows = 0,
    this.flagged = 0,
    this.trailingBytes = 0,
    this.warnings = const [],
    this.dataThrough,
  });

  final String code;
  final IngestStatus status;

  /// Rows the server stored for this type.
  final int rows;
  final int dropped;
  final int flagged;
  final int trailingBytes;
  final List<String> warnings;

  /// Newest record time the server holds for this type, when it reports one.
  final DateTime? dataThrough;

  /// Detail pages the server could not link to a workout: the sum of `count=`
  /// on every `unmatched_workout_detail offset=0 count=41` warning (a warning
  /// without a count is one page).
  int get unmatchedWorkoutDetail {
    var total = 0;
    for (final warning in warnings) {
      if (!warning.startsWith(unmatchedWorkoutDetailWarning)) continue;
      final count = RegExp(r'count=(\d+)').firstMatch(warning)?.group(1);
      total += count == null ? 1 : int.parse(count);
    }
    return total;
  }

  /// A structural rejection, distinct from every other partial: the bytes
  /// cannot be repaired by sending them again.
  bool get typeRejected => warnings.any((w) => w.startsWith(typeRejectedWarning));

  factory IngestTypeResult.fromJson(String code, Object? raw) {
    if (raw is! Map) {
      throw ProtocolException('Ingest type $code is not an object');
    }
    final map = Map<String, dynamic>.from(raw);
    final status = IngestStatus.parse(map['status']);
    if (status == null) {
      throw ProtocolException('Ingest type $code has an unknown status');
    }
    final dropped = map['dropped'];
    if (dropped is! num) {
      throw ProtocolException('Ingest type $code has a non-numeric dropped');
    }
    return IngestTypeResult(
      code: code,
      status: status,
      dropped: dropped.toInt(),
      rows: _count(map, 'rows', code),
      flagged: _count(map, 'flagged', code),
      trailingBytes: _count(map, 'trailingBytes', code),
      warnings: _warnings(map['warnings'], code),
      dataThrough: _instant(map['dataThrough'], code),
    );
  }

  /// An absent count is zero; a present one must be a number.
  static int _count(Map<String, dynamic> map, String key, String code) {
    final value = map[key];
    if (value == null) return 0;
    if (value is! num) {
      throw ProtocolException('Ingest type $code has a non-numeric $key');
    }
    return value.toInt();
  }

  static List<String> _warnings(Object? raw, String code) {
    if (raw == null) return const [];
    if (raw is! List) {
      throw ProtocolException('Ingest type $code has no warnings list');
    }
    return List.unmodifiable(raw.map((e) => e.toString()));
  }

  static DateTime? _instant(Object? raw, String code) {
    if (raw == null) return null;
    final parsed = raw is String ? DateTime.tryParse(raw) : null;
    if (parsed == null) {
      throw ProtocolException('Ingest type $code has a bad dataThrough');
    }
    return parsed.toUtc();
  }
}

/// Typed result of one ingest attempt. A transport 200 alone is not success.
class IngestResult {
  const IngestResult({
    required this.sessionId,
    required this.complete,
    this.types = const {},
    this.warnings = const [],
  });

  final String sessionId;
  final bool complete;
  final Map<String, IngestTypeResult> types;
  final List<String> warnings;

  /// Readable partials the server committed. Sending them again does not
  /// repair them, so they are never resent; structural rejections are in
  /// [rejectedCodes] instead.
  List<String> get partialCodes => types.values
      .where((t) => t.status == IngestStatus.partial && !t.typeRejected)
      .map((t) => t.code)
      .toList();

  /// Types the server rejected structurally. They are fetched again on the
  /// next sync under a new session id. A rejection of 0x05 or 0x06 covers
  /// both, because the two share one mark.
  Set<String> get rejectedCodes {
    final codes = {
      for (final type in types.values)
        if (type.typeRejected) type.code,
    };
    if (codes.any(workoutPairCodes.contains)) codes.addAll(workoutPairCodes);
    return codes;
  }

  int get droppedRows => types.values.fold(0, (sum, t) => sum + t.dropped);

  /// Rows the server confirmed as stored. A rejected type stored none, and
  /// a workout type beside a rejected one is not counted either.
  int get storedRows {
    final rejected = rejectedCodes;
    return types.values
        .where((t) => !rejected.contains(t.code))
        .fold(0, (sum, t) => sum + t.rows);
  }

  /// Parses a C2 response, rejecting shapes the contract does not allow.
  factory IngestResult.fromJson(
    Map<String, dynamic> j, {
    String? expectedSessionId,
  }) {
    final sessionId = j['sessionId'];
    if (sessionId is! String || sessionId.isEmpty) {
      throw const ProtocolException('Ingest response has no sessionId');
    }
    if (expectedSessionId != null && sessionId != expectedSessionId) {
      throw ProtocolException(
        'Ingest response is for $sessionId, expected $expectedSessionId',
      );
    }
    final complete = j['complete'];
    if (complete is! bool) {
      throw const ProtocolException('Ingest response has no complete flag');
    }
    final rawTypes = j['types'];
    if (rawTypes is! Map) {
      throw const ProtocolException('Ingest response has no types map');
    }
    final warnings = j['warnings'];
    if (warnings is! List) {
      throw const ProtocolException('Ingest response has no warnings list');
    }
    final types = <String, IngestTypeResult>{};
    rawTypes.forEach((key, value) {
      types[key.toString()] = IngestTypeResult.fromJson(key.toString(), value);
    });
    return IngestResult(
      sessionId: sessionId,
      complete: complete,
      types: types,
      warnings: warnings.map((e) => e.toString()).toList(),
    );
  }
}
