import 'package:heliolytics/app/core/ist_time.dart' show formatRoundStartIst;

/// One page of a paged Huami activity-fetch: where it starts in the uploaded
/// blob and the facts its START reply gave (ticket 125). Each round has its
/// own device-reported [roundStart].
///
/// Every START fact is optional so a page built without a START reply (a
/// paired workout page, an older caller) still anchors.
class SyncPageAnchor {
  final int byteOffset;
  final DateTime roundStart;

  /// START status byte.
  final int? status;

  /// START size: the packet count the strap announced for the page.
  final int? size;

  /// START header time as an instant.
  final DateTime? headerTime;

  /// Signed quarter-hours of the START header's zone byte.
  final int? tzQuarterHours;

  /// START reply bytes from index 15 on, as lowercase hex (may be empty).
  final String? expansionHex;

  /// Whether the START reply flagged the page as zlib. The uploaded bytes are
  /// the inflated page either way.
  final bool? compressed;

  /// Bytes the page took on the wire (the compressed size for a compressed
  /// page).
  final int? wireSize;

  /// Workout (fitness track) start the page's bytes belong to, as u32 Unix
  /// seconds. Set only on a 0x06 page whose track start matches exactly one
  /// summary; an ambiguous page carries none.
  final int? workoutTrackId;

  const SyncPageAnchor({
    required this.byteOffset,
    required this.roundStart,
    this.status,
    this.size,
    this.headerTime,
    this.tzQuarterHours,
    this.expansionHex,
    this.compressed,
    this.wireSize,
    this.workoutTrackId,
  });

  /// The same page at another blob offset, as when an upload is cut.
  SyncPageAnchor withByteOffset(int offset) => SyncPageAnchor(
    byteOffset: offset,
    roundStart: roundStart,
    status: status,
    size: size,
    headerTime: headerTime,
    tzQuarterHours: tzQuarterHours,
    expansionHex: expansionHex,
    compressed: compressed,
    wireSize: wireSize,
    workoutTrackId: workoutTrackId,
  );

  /// The same page with the workout it belongs to.
  SyncPageAnchor withWorkoutTrackId(int id) => SyncPageAnchor(
    byteOffset: byteOffset,
    roundStart: roundStart,
    status: status,
    size: size,
    headerTime: headerTime,
    tzQuarterHours: tzQuarterHours,
    expansionHex: expansionHex,
    compressed: compressed,
    wireSize: wireSize,
    workoutTrackId: id,
  );

  Map<String, dynamic> toJson() => {
    'byteOffset': byteOffset,
    'roundStart': formatRoundStartIst(roundStart),
    if (status != null) 'status': status,
    if (size != null) 'size': size,
    if (headerTime != null) 'headerTime': headerTime!.toUtc().toIso8601String(),
    if (tzQuarterHours != null) 'tzQuarterHours': tzQuarterHours,
    if (expansionHex != null) 'expansionHex': expansionHex,
    if (compressed != null) 'compressed': compressed,
    if (wireSize != null) 'wireSize': wireSize,
    if (workoutTrackId != null) 'workoutTrackId': workoutTrackId,
  };
}
