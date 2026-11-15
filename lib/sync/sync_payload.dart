import 'dart:typed_data';

import 'package:heliolytics/sync/session.dart';
import 'package:heliolytics/sync/session_catalog.dart';

/// A fetched session held in memory until the server accepts its upload.
class SyncPayload {
  final Session session;
  final SessionCatalog catalog;
  final Map<String, Uint8List> rawByCode;

  const SyncPayload({
    required this.session,
    required this.catalog,
    required this.rawByCode,
  });
}
