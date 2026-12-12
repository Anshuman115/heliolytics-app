import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';

/// A fetched session held in memory until the server accepts its upload.
class SyncPayload {
  final Session session;
  final SessionCatalog catalog;
  final Map<String, Uint8List> rawByCode;

  /// Types whose fetch stopped before completing, by catalog code. In memory
  /// only: never encoded into the upload.
  final Map<String, TypeFetchOutcome> incompleteTypes;

  const SyncPayload({
    required this.session,
    required this.catalog,
    required this.rawByCode,
    this.incompleteTypes = const {},
    this.probe = const [],
  });

  /// Every query reply of the connection in receipt order, uploaded as
  /// `probe_raw.bin`.
  final List<ProbeEntry> probe;

  /// The same payload with [entries] as its probe replies.
  SyncPayload withProbe(List<ProbeEntry> entries) => SyncPayload(
    session: session,
    catalog: catalog,
    rawByCode: rawByCode,
    incompleteTypes: incompleteTypes,
    probe: entries,
  );
}
