/// How a record type takes part in a production sync.
enum RecordUse {
  /// Fetched, uploaded, and reported by the server's per-type coverage.
  measured,

  /// Fetched and uploaded as raw bytes only. The server stores no measurement
  /// for it and reports no coverage, so it always refetches the full backfill
  /// window.
  rawOnly,

  /// Known to the raw dump tool; never part of a production sync.
  dumpOnly,
}

/// How the records in a type's stream are laid out. Paging reads this to find
/// the time of the last record received.
enum RecordLayout {
  /// Minute-spaced samples counted from the round's start time.
  roundRelative,

  /// Fixed-size records whose first four bytes are a Unix timestamp (LE).
  epochStamped,

  /// Protobuf workout summaries. One can straddle a page boundary, so paging
  /// parses the whole stream received so far.
  workoutSummary,

  /// Workout detail blobs found by header scan.
  workoutDetail,

  /// No layout is parsed, so a fetch is a single round.
  opaque,
}

/// How far the next START moves past the last time a page yields. Workout
/// pages hold one workout each, keyed by its track id, so they advance one
/// second; every other laid out type is minute spaced.
Duration cursorAdvanceFor(RecordLayout? layout) => switch (layout) {
  RecordLayout.workoutSummary || RecordLayout.workoutDetail =>
    const Duration(seconds: 1),
  _ => const Duration(minutes: 1),
};

/// Failed exchanges allowed per type per sync, including codes the table does
/// not know.
const int defaultFailedExchangeBudget = 3;

class StrapRecordType {
  StrapRecordType(
    this.code,
    this.label, {
    this.use = RecordUse.dumpOnly,
    this.layout = RecordLayout.opaque,
    this.stride = 0,
    this.wideStride,
    this.header,
    this.maxRounds = 400,
    this.timeout = const Duration(minutes: 10),
    this.failedExchangeBudget = defaultFailedExchangeBudget,
  }) : key = strapRecordKey(code);

  final int code;

  /// Wire form of [code]: catalog `code`, coverage and ingest keys.
  final String key;
  final String label;
  final RecordUse use;
  final RecordLayout layout;

  /// Record size in bytes for [RecordLayout.roundRelative] and
  /// [RecordLayout.epochStamped].
  final int stride;

  /// Record size used instead when the stream length divides by it. Type 0x01
  /// streams hold either 4- or 8-byte records.
  final int? wideStride;

  /// Byte that opens an epoch-stamped stream, when it has one.
  final int? header;

  /// Most rounds and longest wait for one fetch of this type. A silent strap
  /// ends the fetch at [timeout] with what arrived.
  final int maxRounds;
  final Duration timeout;

  /// Failed exchanges one fetch of this type may spend, shared across pages.
  /// Each failure but the last re-requests the same cursor.
  final int failedExchangeBudget;

  bool get isProduction => use != RecordUse.dumpOnly;
  bool get isMeasured => use == RecordUse.measured;

  /// Multipart part name and catalog file name for the raw bytes.
  String get rawFileName => strapRawFileName(code);

  int strideFor(int rawLength) {
    final wide = wideStride;
    return wide != null && rawLength % wide == 0 ? wide : stride;
  }
}

/// The only list of strap record types. Order is production fetch order.
final List<StrapRecordType> strapRecordTypes = [
  StrapRecordType(
    0x01,
    'HR samples',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 4,
    wideStride: 8,
  ),
  StrapRecordType(0x02, 'Manual HR — not fetched (empty on device)'),
  StrapRecordType(
    0x05,
    'Workouts',
    use: RecordUse.measured,
    layout: RecordLayout.workoutSummary,
    failedExchangeBudget: 1,
    maxRounds: 100,
    timeout: const Duration(seconds: 150),
  ),
  StrapRecordType(
    0x06,
    'Workout details',
    use: RecordUse.measured,
    layout: RecordLayout.workoutDetail,
    failedExchangeBudget: 1,
    maxRounds: 100,
    timeout: const Duration(seconds: 150),
  ),
  StrapRecordType(0x07, 'Debug logs — not fetched (~20 MB firmware log)'),
  StrapRecordType(0x0D, 'PAI scores', use: RecordUse.measured),
  StrapRecordType(0x12, 'Stress manual — not fetched'),
  StrapRecordType(
    0x13,
    'Stress auto',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 1,
  ),
  StrapRecordType(
    0x25,
    'SpO2',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 65,
    header: 0x02,
  ),
  StrapRecordType(
    0x26,
    'Sleep-breathing placeholders - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 30,
    header: 0x02,
  ),
  StrapRecordType(0x27, 'Accelerometer — not fetched (raw wrist XYZ)'),
  StrapRecordType(0x2C, 'Device metadata — not fetched (rejected)'),
  StrapRecordType(
    0x2E,
    'Temperature',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 8,
  ),
  StrapRecordType(
    0x38,
    'Sleep resp rate',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 8,
  ),
  StrapRecordType(0x39, 'Not used - daily readiness'),
  StrapRecordType(0x3A, 'Not used - resting HR'),
  StrapRecordType(0x3B, 'Training-load snapshot - not ingested'),
  StrapRecordType(
    0x3D,
    'Max HR — unparsed',
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),
  StrapRecordType(0x46, 'Continuous HR (PPG session)', use: RecordUse.measured),
  StrapRecordType(
    0x48,
    'Sleep session',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 594,
  ),
  StrapRecordType(
    0x49,
    'HRV',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),
  StrapRecordType(0x4A, 'HRV trend — not fetched'),
  StrapRecordType(0x4E, 'Sleep segments — unparsed'),
  StrapRecordType(0x55, 'RR intervals — not fetched (~9 MB)'),
  StrapRecordType(0x57, 'RR blocks — not fetched (~1.8 MB)'),
  StrapRecordType(0x58, 'Raw PPG dump — not fetched'),
];

final Map<int, StrapRecordType> _byCode = {
  for (final type in strapRecordTypes) type.code: type,
};

/// Types a normal sync fetches and uploads, in fetch order.
final List<StrapRecordType> productionRecordTypes = List.unmodifiable(
  strapRecordTypes.where((type) => type.isProduction),
);

/// Wire keys of [productionRecordTypes].
final List<String> productionFetchTypeCodes = List.unmodifiable(
  productionRecordTypes.map((type) => type.key),
);

StrapRecordType? strapRecordType(int code) => _byCode[code];

/// Wire form of a type code, known to the table or not.
String strapRecordKey(int code) =>
    '0x${code.toRadixString(16).padLeft(2, '0').toUpperCase()}';

String strapRawFileName(int code) => '${strapRecordKey(code)}_raw.bin';

/// Label for logs. Codes the app has no knowledge of are probed blind by the
/// dump tool and labelled by number.
String strapRecordLabel(int code) =>
    _byCode[code]?.label ?? 'probe-${strapRecordKey(code).substring(2)}';
