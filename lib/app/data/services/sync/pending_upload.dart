import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';

/// One immutable upload held for a manual retry. The session id, bytes and
/// content type never change between sends; only the signature is fresh.
class PendingUpload {
  const PendingUpload({
    required this.sessionId,
    required this.body,
    required this.contentType,
    required this.destination,
    required this.deviceMac,
    this.missingTypes = const {},
    this.blockedCode,
    this.savedAt,
    this.untaggedDetailPages,
    this.pairMarked = false,
  });

  final String sessionId;
  final Uint8List body;
  final String contentType;

  /// Origin and key identity the bytes were prepared for.
  final String destination;

  /// The strap the bytes came from.
  final String? deviceMac;

  /// Measured types the fetch did not complete, by catalog code.
  final Map<String, TypeFetchOutcome> missingTypes;

  /// When this part was frozen on the phone; null when the saved record did
  /// not carry one.
  final DateTime? savedAt;

  /// Detail pages (0x06) in this part sent without a workout id; null when
  /// the part holds no workout pair entry, or was saved before this was kept.
  final int? untaggedDetailPages;

  /// This part carries the shared 0x05/0x06 mark.
  final bool pairMarked;

  /// Why this upload is blocked (the server's error code, or
  /// `destination_changed`); null while it waits to be sent. A blocked upload
  /// is kept but never sent again.
  final String? blockedCode;

  bool get isBlocked => blockedCode != null;

  /// The same bytes, blocked for [code].
  PendingUpload blocked(String code) => PendingUpload(
    sessionId: sessionId,
    body: body,
    contentType: contentType,
    destination: destination,
    deviceMac: deviceMac,
    missingTypes: missingTypes,
    savedAt: savedAt,
    blockedCode: code,
    untaggedDetailPages: untaggedDetailPages,
    pairMarked: pairMarked,
  );
}

/// One frozen part that still waits: its size and when it was frozen. The
/// part does not carry the kinds of data it holds.
class PendingPartSummary {
  const PendingPartSummary({required this.bytes, this.savedAt});

  final int bytes;

  /// When the part was frozen on the phone; null when the saved record did
  /// not carry one.
  final DateTime? savedAt;

  @override
  bool operator ==(Object other) =>
      other is PendingPartSummary &&
      other.bytes == bytes &&
      other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(bytes, savedAt);
}

/// What the phone holds for the upload queue, and how much of the current
/// send has been confirmed. Read-only: nothing here changes what is sent.
class PendingUploadSummary {
  const PendingUploadSummary({
    this.parts = 0,
    this.items = const [],
    this.bytes = 0,
    this.sentBytes = 0,
    this.totalBytes = 0,
    this.oldestAt,
    this.blockedParts = 0,
    this.blockedBytes = 0,
    this.blockedCode,
  });

  /// Nothing is waiting.
  static const PendingUploadSummary none = PendingUploadSummary();

  /// How many frozen parts still wait, the one being sent included.
  final int parts;

  /// The parts that still wait, in send order (the one being sent first).
  final List<PendingPartSummary> items;

  /// The bytes of every part that still waits, the one being sent included.
  final int bytes;

  /// The bytes of the parts the server confirmed in the current send.
  final int sentBytes;

  /// The bytes the current send started with; 0 before a send starts.
  final int totalBytes;

  /// When the oldest part still waiting was frozen on the phone; null when no
  /// waiting part carries a time.
  final DateTime? oldestAt;

  /// How many kept uploads are blocked and never sent again, and their bytes.
  final int blockedParts;
  final int blockedBytes;

  /// The code of the newest blocked upload; null when none is blocked.
  final String? blockedCode;

  bool get hasPending => parts > 0;

  bool get hasBlocked => blockedParts > 0;

  @override
  bool operator ==(Object other) =>
      other is PendingUploadSummary &&
      other.parts == parts &&
      listEquals(other.items, items) &&
      other.bytes == bytes &&
      other.sentBytes == sentBytes &&
      other.totalBytes == totalBytes &&
      other.oldestAt == oldestAt &&
      other.blockedParts == blockedParts &&
      other.blockedBytes == blockedBytes &&
      other.blockedCode == blockedCode;

  @override
  int get hashCode => Object.hash(
    parts,
    Object.hashAll(items),
    bytes,
    sentBytes,
    totalBytes,
    oldestAt,
    blockedParts,
    blockedBytes,
    blockedCode,
  );
}
