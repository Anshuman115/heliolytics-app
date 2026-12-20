import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/sync/dump_entry.dart';

class SessionCatalog {
  final List<DumpEntry> chunked;
  final HealthConfigSnapshot? strapConfig;

  const SessionCatalog({required this.chunked, this.strapConfig});
}
