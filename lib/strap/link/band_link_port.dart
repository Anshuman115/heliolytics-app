import 'dart:typed_data';

import 'package:heliolytics/strap/fetch/sync_page_anchor.dart';

enum TypeFetchOutcome { complete, timedOut, disconnected }

class BandLinkDisconnectedException implements Exception {
  const BandLinkDisconnectedException();

  @override
  String toString() => 'Strap disconnected during sync';
}

typedef TypeFetchResult = ({
  Uint8List raw,
  int expected,
  TypeFetchOutcome outcome,
  DateTime? roundStart,
  List<SyncPageAnchor> roundSegments,
});

/// What a sync fetch needs from the strap.
abstract class BandLinkPort {
  Future<TypeFetchResult> fetchCode(int code, DateTime since);

  int? get batteryPercent;
}
