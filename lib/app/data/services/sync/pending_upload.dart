import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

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
}

/// What the phone holds for the upload queue, and how much of the current
/// send has been confirmed. Read-only: nothing here changes what is sent.
class PendingUploadSummary {
  const PendingUploadSummary({
    this.parts = 0,
    this.bytes = 0,
    this.sentBytes = 0,
    this.totalBytes = 0,
  });

  /// Nothing is waiting.
  static const PendingUploadSummary none = PendingUploadSummary();

  /// How many frozen parts still wait, the one being sent included.
  final int parts;

  /// The bytes of every part that still waits, the one being sent included.
  final int bytes;

  /// The bytes of the parts the server confirmed in the current send.
  final int sentBytes;

  /// The bytes the current send started with; 0 before a send starts.
  final int totalBytes;

  bool get hasPending => parts > 0;

  @override
  bool operator ==(Object other) =>
      other is PendingUploadSummary &&
      other.parts == parts &&
      other.bytes == bytes &&
      other.sentBytes == sentBytes &&
      other.totalBytes == totalBytes;

  @override
  int get hashCode => Object.hash(parts, bytes, sentBytes, totalBytes);
}

/// Carries a Cloud API configuration change to whoever holds a pending upload,
/// without the configuration code knowing the sync orchestrator.
class PendingUploadInvalidation {
  final List<void Function()> _listeners = [];

  void add(void Function() listener) => _listeners.add(listener);

  void remove(void Function() listener) => _listeners.remove(listener);

  void invalidate() {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }
}

final pendingUploadInvalidationProvider = Provider<PendingUploadInvalidation>(
  (ref) => PendingUploadInvalidation(),
);
