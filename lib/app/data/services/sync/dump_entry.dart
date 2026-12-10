import 'package:heliolytics/app/core/ist_time.dart' show formatRoundStartIst;
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';

class DumpEntry {
  final String code;
  final DumpStatus status;
  final int samples, bytes;
  final String? file;

  /// Device-reported roundStart from the first fetch round (round-relative types).
  final DateTime? roundStart;

  /// Per-page anchors from paged Huami activity-fetch.
  final List<SyncPageAnchor> roundSegments;

  const DumpEntry({
    required this.code,
    required this.status,
    required this.samples,
    required this.bytes,
    this.file,
    this.roundStart,
    this.roundSegments = const [],
  });

  Map<String, dynamic> toJson() => {
    'code': code,
    'status': status.name,
    'samples': samples,
    'bytes': bytes,
    if (file != null) 'file': file,
    if (roundStart != null) 'roundStart': formatRoundStartIst(roundStart!),
    if (roundSegments.isNotEmpty)
      'roundSegments': roundSegments.map((s) => s.toJson()).toList(),
  };
}
