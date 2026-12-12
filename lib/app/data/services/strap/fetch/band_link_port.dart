import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';

/// Why a type fetch ended. Only [complete] means the strap's data for the type
/// was fully received and accepted.
enum TypeFetchOutcome {
  /// The strap had nothing newer, or every page was accepted up to the cursor.
  complete,

  /// The START reply refused the request, or a completion reply reported a
  /// failure status.
  refused,

  /// The START reply could not be read or lacked its start time.
  malformed,

  /// A page failed validation.
  badPage,

  /// The strap repeated an earlier page. Produced from the START-reply rules.
  cyclic,

  /// The strap is in fast-charge mode. Produced from the START-reply rules.
  fastCharge,

  /// A control write failed.
  writeFailed,

  /// The deadline passed; accepted pages are returned.
  timedOut,

  /// The link dropped during the fetch.
  disconnected,

  /// The fetch raised an error before returning a type result.
  failed,
}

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

abstract class BandLinkPort {
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
  });

  /// One START/FETCH/ACK exchange at [since], without paging. The workout job
  /// uses it to pair each summary page with its detail page at one cursor.
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  });

  int? get batteryPercent;

  /// Every query reply of this connection so far, in receipt order.
  List<ProbeEntry> get probeEntries;

  /// The feature bits the strap reported this connection, or null when the
  /// ask failed.
  StrapFeatureBits? get featureBits;

  /// The record types the strap advertises, queried once per connection and
  /// not cached after a failure.
  Future<StrapAdvertisedTypes?> readAdvertisedTypes();
}
