import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

/// One raw file in an upload part. A sliced file carries its own catalog entry
/// with the offsets rebased to the slice.
class _PartFile {
  const _PartFile(this.type, this.bytes, [this.entry]);

  final StrapRecordType type;
  final Uint8List bytes;
  final DumpEntry? entry;
}

/// Raw files of one upload part, in fetch order.
class _Part {
  final List<_PartFile> files = [];
  int bytes = 0;

  void add(_PartFile file) {
    files.add(file);
    bytes += file.bytes.length;
  }
}

/// Splits one fetched session into uploads that each stay within
/// [budgetBytes] of raw file bytes, so a full backfill never hits the
/// server's body cap.
///
/// Types keep the fetch order. A type larger than the budget on its own is cut
/// at its catalog page offsets, so every piece starts a new upload.
///
/// The firmware log (0x07) is the one exception: when it alone exceeds
/// [budgetBytes] it is not cut. It goes whole in its own last part, which the
/// server accepts up to [largeBudgetBytes] (session, catalog and 0x07 only, so
/// no probe or channel job replies ride along). That part keeps 0x07's catalog
/// entry and cursor. When no other part exists it carries the whole catalog
/// (every type's status and the health settings), and the probe is not sent.
///
/// Workouts (0x05) and their details (0x06) share one mark, so they stay in
/// the same part. When the two together exceed the budget, both marks are left
/// out of the catalog: a mark that moved for one of them alone would skip the
/// other.
List<SyncPayload> splitForUpload(
  SyncPayload source, {
  required int budgetBytes,
  required int largeBudgetBytes,
}) {
  final types = <StrapRecordType>[];
  var total = 0;
  for (final type in productionRecordTypes) {
    final raw = source.rawByCode[type.key];
    if (raw == null || raw.isEmpty) continue;
    types.add(type);
    total += raw.length;
  }
  if (total <= budgetBytes) return [source];

  StrapRecordType? log;
  final logRaw = source.rawByCode[_logKey];
  if (logRaw != null && logRaw.length > budgetBytes) {
    if (logRaw.length > largeBudgetBytes) {
      throw const IngestEncodingException(
        'One strap page is larger than the upload limit.',
      );
    }
    log = types.firstWhere((t) => t.key == _logKey);
    types.remove(log);
  }

  var payload = source;
  final pair = types.where((t) => _pairKeys.contains(t.key)).toList();
  final pairBytes = pair.fold<int>(
    0,
    (sum, t) => sum + source.rawByCode[t.key]!.length,
  );
  final pairFits = pair.length == 2 && pairBytes <= budgetBytes;
  if (pair.length == 2 && !pairFits) payload = _withoutPairMarks(payload);

  final parts = <_Part>[];
  var current = _Part();
  for (var i = 0; i < types.length; i++) {
    final type = types[i];
    final raw = payload.rawByCode[type.key]!;
    if (pairFits && type.key == _pairKeys.first) {
      // The pair is adjacent in fetch order: 0x05 then 0x06.
      final files = [
        for (final t in pair) _PartFile(t, payload.rawByCode[t.key]!),
      ];
      if (current.bytes + pairBytes > budgetBytes && current.files.isNotEmpty) {
        parts.add(current);
        current = _Part();
      }
      files.forEach(current.add);
      i++;
      continue;
    }
    if (raw.length <= budgetBytes) {
      if (current.bytes + raw.length <= budgetBytes) {
        current.add(_PartFile(type, raw));
      } else {
        parts.add(current);
        current = _Part()..add(_PartFile(type, raw));
      }
      continue;
    }
    if (current.files.isNotEmpty) {
      parts.add(current);
      current = _Part();
    }
    for (final piece in _cut(type, raw, payload, budgetBytes)) {
      parts.add(_Part()..add(piece));
    }
  }
  if (current.files.isNotEmpty) parts.add(current);
  // Channel job replies and the probe need a first part even when no record
  // type is left for it.
  if (log != null && parts.isEmpty && _hasJobFiles(payload)) {
    parts.add(_Part());
  }

  final result = [
    for (var i = 0; i < parts.length; i++)
      _partPayload(payload, parts[i], i + 1),
  ];
  if (log != null) {
    result.add(
      _largePayload(payload, log, result.length + 1, alone: result.isEmpty),
    );
  }
  return result;
}

const String _logKey = '0x07';

bool _hasJobFiles(SyncPayload payload) =>
    channelJobParts.any((job) => payload.rawByCode[job]?.isNotEmpty ?? false);

/// The part holding only the firmware log page. Its catalog is 0x07's entry,
/// or the whole catalog when it is the only part, so no type status or health
/// setting is lost.
SyncPayload _largePayload(
  SyncPayload source,
  StrapRecordType log,
  int index, {
  required bool alone,
}) {
  final session = source.session;
  return SyncPayload(
    session: index == 1
        ? session
        : Session(
            sessionId: _partSessionId(session.sessionId, index),
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            deviceMac: session.deviceMac,
            batteryPercent: session.batteryPercent,
          ),
    catalog: alone
        ? source.catalog
        : SessionCatalog(
            chunked: List.unmodifiable([
              for (final entry in source.catalog.chunked)
                if (entry.code == log.key) entry,
            ]),
          ),
    rawByCode: Map.unmodifiable({log.key: source.rawByCode[log.key]!}),
    incompleteTypes: source.incompleteTypes,
  );
}

const Set<String> _pairKeys = {'0x05', '0x06'};

/// [payload] with the 0x05 and 0x06 marks removed from its catalog.
SyncPayload _withoutPairMarks(SyncPayload payload) => SyncPayload(
  session: payload.session,
  catalog: SessionCatalog(
    chunked: List.unmodifiable([
      for (final entry in payload.catalog.chunked)
        if (_pairKeys.contains(entry.code) && entry.cursor != null)
          DumpEntry(
            code: entry.code,
            status: entry.status,
            samples: entry.samples,
            bytes: entry.bytes,
            file: entry.file,
            roundStart: entry.roundStart,
            roundSegments: entry.roundSegments,
          )
        else
          entry,
    ]),
    strapConfig: payload.catalog.strapConfig,
  ),
  rawByCode: payload.rawByCode,
  incompleteTypes: payload.incompleteTypes,
  probe: payload.probe,
);

/// Cuts [raw] at the catalog page offsets of [type]. Each piece holds whole
/// pages and stays within [budget].
List<_PartFile> _cut(
  StrapRecordType type,
  Uint8List raw,
  SyncPayload payload,
  int budgetBytes,
) {
  DumpEntry? entry;
  for (final candidate in payload.catalog.chunked) {
    if (candidate.code == type.key) {
      entry = candidate;
      break;
    }
  }
  if (entry == null || entry.roundSegments.isEmpty) {
    throw const IngestEncodingException(
      'One strap page is larger than the upload limit.',
    );
  }
  final segments = entry.roundSegments;

  // Offset 0 is always a cut point, so bytes before the first anchor are
  // never dropped.
  final bounds = <int>{
    0,
    for (final segment in segments)
      if (segment.byteOffset > 0 && segment.byteOffset < raw.length)
        segment.byteOffset,
  }.toList()..sort();
  bounds.add(raw.length);

  final files = <_PartFile>[];
  var start = 0;
  while (start < bounds.length - 1) {
    final startOffset = bounds[start];
    if (bounds[start + 1] - startOffset > budgetBytes) {
      throw const IngestEncodingException(
        'One strap page is larger than the upload limit.',
      );
    }
    var end = start + 1;
    while (end + 1 < bounds.length &&
        bounds[end + 1] - startOffset <= budgetBytes) {
      end++;
    }
    final endOffset = bounds[end];
    final pieceSegments = [
      for (final segment in segments)
        if (segment.byteOffset >= startOffset && segment.byteOffset < endOffset)
          segment.withByteOffset(segment.byteOffset - startOffset),
    ];
    files.add(
      _PartFile(
        type,
        Uint8List.sublistView(raw, startOffset, endOffset),
        DumpEntry(
          code: entry.code,
          status: entry.status,
          // The server does not read samples; only the first part keeps it.
          samples: files.isEmpty ? entry.samples : 0,
          bytes: endOffset - startOffset,
          file: entry.file,
          // A piece starting at 0 without its own anchor keeps the
          // entry's round start.
          roundStart:
              pieceSegments.isNotEmpty && pieceSegments.first.byteOffset == 0
              ? pieceSegments.first.roundStart
              : entry.roundStart,
          roundSegments: pieceSegments,
          // Only the last piece may move the cursor: an earlier piece alone
          // has not delivered the pages after it.
          cursor: end == bounds.length - 1 ? entry.cursor : null,
        ),
      ),
    );
    start = end;
  }
  return files;
}

SyncPayload _partPayload(SyncPayload source, _Part part, int index) {
  final overrides = <String, DumpEntry>{
    for (final file in part.files)
      if (file.entry != null) file.type.key: file.entry!,
  };
  final codes = {for (final file in part.files) file.type.key};
  // Each part lists the entries of its own files. Entries with no file at
  // all (refused or empty types) go with the first part.
  final catalog = SessionCatalog(
    chunked: List.unmodifiable([
      for (final entry in source.catalog.chunked)
        if (codes.contains(entry.code))
          overrides[entry.code] ?? entry
        else if (index == 1 && channelJobParts.contains(entry.code))
          entry
        else if (index == 1 && (source.rawByCode[entry.code]?.isEmpty ?? true))
          entry,
    ]),
    // The health settings belong to the session, so the first part carries
    // them.
    strapConfig: index == 1 ? source.catalog.strapConfig : null,
  );
  final session = source.session;
  return SyncPayload(
    session: index == 1
        ? session
        : Session(
            sessionId: _partSessionId(session.sessionId, index),
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            deviceMac: session.deviceMac,
            batteryPercent: session.batteryPercent,
          ),
    catalog: catalog,
    rawByCode: Map.unmodifiable({
      for (final file in part.files) file.type.key: file.bytes,
      // Channel job replies are small; the first part carries them.
      if (index == 1)
        for (final job in channelJobParts)
          if (source.rawByCode[job] != null) job: source.rawByCode[job]!,
    }),
    incompleteTypes: source.incompleteTypes,
    // The probe replies belong to the session, so the first part carries them.
    probe: index == 1 ? source.probe : const [],
  );
}

/// Keeps the session id within the 64-character upload limit by cutting the
/// base id from the end.
String _partSessionId(String id, int part) {
  final suffix = '-p$part';
  final room = 64 - suffix.length;
  final base = id.length > room ? id.substring(0, room) : id;
  return '$base$suffix';
}
