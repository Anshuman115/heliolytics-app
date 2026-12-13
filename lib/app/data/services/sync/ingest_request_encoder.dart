import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

/// Raised when a session cannot be encoded as a C2 upload.
class IngestEncodingException implements Exception {
  const IngestEncodingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A finalized multipart body with its frozen Content-Type.
class EncodedIngestRequest {
  const EncodedIngestRequest({
    required this.sessionId,
    required this.body,
    required this.contentType,
  });

  final String sessionId;
  final Uint8List body;
  final String contentType;
}

/// Builds the C2 multipart body exactly once, so signing and sending see the
/// same bytes and boundary.
class IngestRequestEncoder {
  IngestRequestEncoder({
    this.maxBytes = 16 * 1024 * 1024,
    this.maxLargeBytes = 32 * 1024 * 1024,
    this.maxParts = 40,
  });

  static final RegExp _sessionIdPattern = RegExp(r'^[\x20-\x7E]{1,64}$');
  static final RegExp _macPattern = RegExp(
    r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$',
  );

  final int maxBytes;
  final int maxLargeBytes;
  final int maxParts;

  /// Room for session.json, catalog.json and the multipart headers.
  int get uploadBudget => maxBytes - 256 * 1024;

  /// Room for session.json, catalog.json and the multipart headers of a
  /// firmware log upload.
  int get largeUploadBudget => maxLargeBytes - 256 * 1024;

  Future<EncodedIngestRequest> encode(SyncPayload payload) async {
    final session = payload.session;
    final sessionId = session.sessionId;
    if (!_sessionIdPattern.hasMatch(sessionId)) {
      throw const IngestEncodingException('The session id is not uploadable.');
    }
    final mac = session.deviceMac?.toUpperCase() ?? '';
    if (!_macPattern.hasMatch(mac)) {
      throw const IngestEncodingException(
        'The strap MAC address is missing or invalid.',
      );
    }
    if (session.endedAt.isBefore(session.startedAt)) {
      throw const IngestEncodingException('The session ends before it starts.');
    }

    final files = <MapEntry<StrapRecordType, Uint8List>>[];
    for (final type in productionRecordTypes) {
      final raw = payload.rawByCode[type.key];
      if (raw == null || raw.isEmpty) continue;
      files.add(MapEntry(type, raw));
    }
    final jobFiles = [
      for (final part in channelJobParts)
        if (payload.rawByCode[part]?.isNotEmpty ?? false)
          MapEntry(part, payload.rawByCode[part]!),
    ];
    if (files.isEmpty && jobFiles.isEmpty) {
      throw const IngestEncodingException(
        'This session has no data to upload.',
      );
    }
    final probePart = payload.probe.isEmpty ? 0 : 1;
    if (files.length + jobFiles.length + 2 + probePart > maxParts) {
      throw const IngestEncodingException(
        'Too many upload parts for one session.',
      );
    }

    // The server takes a body over the normal cap only when it holds the
    // session, the catalog and the firmware log (0x07) and nothing else.
    final isLarge =
        files.length == 1 &&
        files.first.key.key == '0x07' &&
        jobFiles.isEmpty &&
        probePart == 0;

    final form = FormData();
    form.files.add(
      MapEntry(
        'session',
        MultipartFile.fromString(
          jsonEncode(_sessionJson(payload, mac)),
          filename: 'session.json',
        ),
      ),
    );
    form.files.add(
      MapEntry(
        'catalog',
        MultipartFile.fromString(
          jsonEncode(_catalogJson(payload)),
          filename: 'catalog.json',
        ),
      ),
    );
    for (final file in files) {
      form.files.add(
        MapEntry(
          file.key.rawFileName,
          MultipartFile.fromBytes(file.value, filename: file.key.rawFileName),
        ),
      );
    }

    for (final job in jobFiles) {
      form.files.add(
        MapEntry(
          '${job.key}_raw.bin',
          MultipartFile.fromBytes(job.value, filename: '${job.key}_raw.bin'),
        ),
      );
    }

    if (probePart == 1) {
      form.files.add(
        MapEntry(
          'probe_raw.bin',
          MultipartFile.fromBytes(
            encodeProbePart(payload.probe),
            filename: 'probe_raw.bin',
          ),
        ),
      );
    }

    final contentType = 'multipart/form-data; boundary=${form.boundary}';
    final body = await _collect(form, isLarge ? maxLargeBytes : maxBytes);
    return EncodedIngestRequest(
      sessionId: sessionId,
      body: body,
      contentType: contentType,
    );
  }

  Map<String, dynamic> _sessionJson(SyncPayload payload, String mac) => {
    'sessionId': payload.session.sessionId,
    'startedAt': payload.session.startedAt.toUtc().toIso8601String(),
    'endedAt': payload.session.endedAt.toUtc().toIso8601String(),
    'deviceMac': mac,
    'batteryPercent': payload.session.batteryPercent,
  };

  /// The app never produces unsolicited entries, so that list is always empty.
  Map<String, dynamic> _catalogJson(SyncPayload payload) => {
    'sessionId': payload.session.sessionId,
    'chunked': payload.catalog.chunked.map((e) => e.toJson()).toList(),
    'unsolicited': const [],
    if (payload.catalog.strapConfig != null)
      'strapConfig': payload.catalog.strapConfig!.toJson(),
  };

  Future<Uint8List> _collect(FormData form, int limit) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in form.finalize()) {
      builder.add(chunk);
      if (builder.length > limit) {
        throw const IngestEncodingException(
          'The upload is larger than the upload limit.',
        );
      }
    }
    return builder.takeBytes();
  }
}
