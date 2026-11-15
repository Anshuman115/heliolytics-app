import 'package:heliolytics/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/sync/dump_entry.dart';

class SessionCatalog {
  final String sessionId;
  final List<DumpEntry> chunked;
  final HealthConfigSnapshot? strapConfig;

  const SessionCatalog({
    required this.sessionId,
    required this.chunked,
    this.strapConfig,
  });

  /// The uploaded `catalog.json`. It always carries an empty `unsolicited`
  /// list; the app never produces unsolicited entries.
  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'chunked': chunked.map((e) => e.toJson()).toList(),
    'unsolicited': const [],
    if (strapConfig != null) 'strapConfig': strapConfig!.toJson(),
  };
}
