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
