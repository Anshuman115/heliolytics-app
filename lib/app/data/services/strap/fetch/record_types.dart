/// How a record type takes part in a production sync.
enum RecordUse {
  /// Fetched, uploaded, and reported by the server's per-type coverage.
  measured,

  /// Fetched and uploaded as raw bytes only. The server stores no measurement
  /// for it; its resume point is the cursor in the coverage response.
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

  /// Blocks of `start ts u32, count u16, count bpm bytes`, one byte per
  /// second; 0xFF slots are padding (0x57).
  perSecondBlocks,

  /// Records of `version u8, time u32 (LE)` whose size depends on the version
  /// byte (0x0D PAI: 69, 97, 99 or 102 B).
  versionedEpoch,

  /// One protobuf message per exchange; field 26 is the workout end (epoch s)
  /// (0x3B).
  workoutEffect,

  /// Protobuf workout summaries. One can straddle a page boundary, so paging
  /// parses the whole stream received so far.
  workoutSummary,

  /// Workout detail blobs found by header scan.
  workoutDetail,

  /// No layout is parsed, so a fetch is a single round.
  opaque,
}

/// Step from the last record time to the next START, per type (ticket 123
/// table).
Duration nextStartAdvance(int code) => switch (code) {
  0x3A ||
  0x38 ||
  0x3D ||
  0x3B ||
  0x12 ||
  0x4C ||
  0x55 ||
  0x57 ||
  0x02 ||
  0x42 ||
  0x0D ||
  0x46 ||
  0x05 ||
  0x06 => const Duration(seconds: 1),
  0x25 || 0x26 || 0x27 => const Duration(seconds: 30),
  // 0x01: header + N x 60 s, so the last record plus 60 s with no extra second.
  0x48 || 0x49 || 0x4E || 0x4A || 0x01 => const Duration(minutes: 1),
  // Per-minute records: header + N x 60 s plus 1 s.
  0x13 || 0x58 || 0x2E => const Duration(seconds: 61),
  _ => const Duration(minutes: 1),
};

/// Types with one START per sync and no paging.
const Set<int> singleStartTypes = {0x12, 0x3B, 0x39, 0x2C};

/// Types fetched once per sync from the stored cursor. The cursor is kept
/// until a device capture sets the rule (ticket 122).
const Set<int> keepCursorTypes = {
  0x07,
  0x08,
  0x0B,
  0x11,
  0x1E,
  0x30,
  0x3F,
  0x40,
};

/// Part name of a channel job: `ch<endpoint 4 hex>_<job 2 hex>` (ticket 122).
String channelJobPartName(int endpoint, int job) =>
    'ch${endpoint.toRadixString(16).padLeft(4, '0').toUpperCase()}_'
    '${job.toRadixString(16).padLeft(2, '0').toUpperCase()}';

/// Shape of a [channelJobPartName] as the server keys its coverage row.
final RegExp channelJobPartPattern = RegExp(
  r'^ch[0-9A-Fa-f]{4}_[0-9A-Fa-f]{2}$',
);

/// Every channel job a production sync runs, by part name. Ticket 122 adds
/// the readiness and PAI jobs here; the plan reads a cursor for each.
const List<String> channelJobParts = [paiChannelJobPart];

/// PAI module endpoint, the job opcode that lists its records, and the part
/// name of that job (ticket 122).
const int paiEndpoint = 0x0022;
const int paiJobOp = 0x0C;
const String paiChannelJobPart = 'ch0022_0C';

/// Sleep module endpoint; its version gates type 0x42.
const int sleepEndpoint = 0x0032;

/// Single-START types that still save a cursor after a complete transfer.
const Set<int> singleStartCursorTypes = {0x12, 0x3B};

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
    this.headerOptional = false,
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

  /// A page may start with one version byte of any value. Present when the
  /// page length leaves a remainder of 1 against [stride].
  final bool headerOptional;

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
/// Fetch order of ticket 123: the normal sync plan steps 1 to 21, then the
/// types it never fetches, 0x07 last (about 21 MB per 2 days). Readiness
/// 08/0C/06 and the PAI channel job are channel jobs, not record types
/// (ticket 122).
final List<StrapRecordType> strapRecordTypes = [
  StrapRecordType(
    0x3A,
    'Daily resting HR - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),
  StrapRecordType(
    0x42,
    'Sleep plan - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 59,
    wideStride: 64,
  ),
  StrapRecordType(
    0x48,
    'Sleep session',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 594,
  ),
  StrapRecordType(
    0x01,
    'HR samples',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 4,
    wideStride: 8,
  ),
  StrapRecordType(
    0x05,
    'Workouts',
    use: RecordUse.measured,
    layout: RecordLayout.workoutSummary,
    failedExchangeBudget: 1,
  ),
  StrapRecordType(
    0x06,
    'Workout details',
    use: RecordUse.measured,
    layout: RecordLayout.workoutDetail,
    failedExchangeBudget: 1,
  ),
  StrapRecordType(
    0x49,
    'HRV',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),
  StrapRecordType(
    0x13,
    'Stress auto',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 1,
  ),
  StrapRecordType(
    0x12,
    'Stress manual - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 5,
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
  StrapRecordType(
    0x27,
    'Desaturation events - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 485,
    headerOptional: true,
  ),
  StrapRecordType(
    0x3B,
    'Workout training effect and recovery - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.workoutEffect,
  ),
  StrapRecordType(
    0x0D,
    'PAI scores',
    use: RecordUse.measured,
    layout: RecordLayout.versionedEpoch,
  ),
  StrapRecordType(
    0x38,
    'Sleep resp rate',
    use: RecordUse.measured,
    layout: RecordLayout.epochStamped,
    stride: 8,
  ),
  StrapRecordType(
    0x39,
    'Sleep respiratory events - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 569,
  ),

  StrapRecordType(0x46, 'Continuous HR (PPG session)', use: RecordUse.measured),
  StrapRecordType(
    0x3D,
    'Daily max exercise HR - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),
  StrapRecordType(
    0x4A,
    'Sleep oxygen summary - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 2896,
  ),
  StrapRecordType(
    0x4C,
    'Per-second HR, 5 B records - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 5,
  ),
  StrapRecordType(
    0x57,
    'Per-second HR blocks - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.perSecondBlocks,
  ),
  StrapRecordType(0x58, 'Raw PPG dump — not fetched'),
  StrapRecordType(
    0x4E,
    'SDNN - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 9,
  ),
  StrapRecordType(0x2C, 'Device statistics - raw only', use: RecordUse.rawOnly),

  StrapRecordType(
    0x2E,
    'Temperature',
    use: RecordUse.measured,
    layout: RecordLayout.roundRelative,
    stride: 8,
  ),
  StrapRecordType(
    0x02,
    'Manual HR - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 6,
  ),

  StrapRecordType(
    0x55,
    'Per-second HR, older form - raw only',
    use: RecordUse.rawOnly,
    layout: RecordLayout.epochStamped,
    stride: 5,
  ),
  StrapRecordType(
    0x08,
    'Unknown layout 0x08 - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x0B,
    'Unknown layout 0x0B - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x11,
    'Unknown layout 0x11 - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x1E,
    'Unknown layout 0x1E - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x30,
    'Unknown layout 0x30 - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x3F,
    'Unknown layout 0x3F - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x40,
    'Unknown layout 0x40 - raw only',
    use: RecordUse.rawOnly,
  ),
  StrapRecordType(
    0x07,
    'Firmware log - raw only (about 21 MB)',
    use: RecordUse.rawOnly,
  ),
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
