import 'package:heliolytics/app/core/ist_time.dart' show formatRoundStartIst;

/// One page of a paged Huami activity-fetch (byte offset + roundStart anchor).
/// Each round has its own device-reported [roundStart].
class SyncPageAnchor {
  final int byteOffset;
  final DateTime roundStart;

  const SyncPageAnchor({
    required this.byteOffset,
    required this.roundStart,
  });

  Map<String, dynamic> toJson() => {
        'byteOffset': byteOffset,
        'roundStart': formatRoundStartIst(roundStart),
      };
}
