import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:heliolytics/core/app_paths.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_yielder.dart';
import 'package:heliolytics/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/data/services/sync/dump_entry.dart';
import 'package:heliolytics/data/services/sync/dump_status.dart';
import 'package:heliolytics/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';
import 'package:heliolytics/data/services/sync/sync_window_plan.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// How one record type ended in a dump.
enum DumpTypeOutcome {
  /// Every page up to the strap's newest record arrived (possibly none).
  complete,

  /// The strap does not advertise the type, so it was not requested.
  missing,

  /// The strap refused the request. Any bytes that arrived are kept.
  refused,

  /// The read stopped early; the manifest names why. Bytes read are kept.
  truncated,
}

/// Why a whole dump stopped before every type was read.
enum DumpStopReason { disconnected, fastCharge, userStopped }

/// Where a dump stopped and why.
class DumpStop {
  const DumpStop(this.reason, {this.atType});

  final DumpStopReason reason;

  /// The type being read, or next to read, when the dump stopped.
  final String? atType;

  Map<String, dynamic> toJson() => {
    'reason': reason.name,
    if (atType != null) 'atType': atType,
  };
}

/// One type's line in the manifest.
class DumpTypeRecord {
  const DumpTypeRecord({
    required this.code,
    required this.label,
    required this.outcome,
    required this.bytes,
    this.reason,
    this.file,
    this.since,
    this.requestedAt,
    this.repliedAt,
    this.pages = const [],
    this.cursor,
  });

  final String code;
  final String label;
  final DumpTypeOutcome outcome;

  /// Why the type is refused or truncated: the reader's outcome name.
  final String? reason;
  final int bytes;

  /// The part holding the bytes; null when none arrived.
  final String? file;

  /// The first START the reader sent for the type.
  final DateTime? since;
  final DateTime? requestedAt;
  final DateTime? repliedAt;

  /// The START reply facts of every page, with its place in the part.
  final List<SyncPageAnchor> pages;

  /// The START the next sync would send for the type.
  final DateTime? cursor;

  Map<String, dynamic> toJson() => {
    'code': code,
    'label': label,
    'outcome': outcome.name,
    if (reason != null) 'reason': reason,
    'bytes': bytes,
    if (file != null) 'file': file,
    if (since != null) 'since': _utc(since!),
    if (requestedAt != null) 'requestedAt': _utc(requestedAt!),
    if (repliedAt != null) 'repliedAt': _utc(repliedAt!),
    if (pages.isNotEmpty) 'pages': [for (final p in pages) p.toJson()],
    if (cursor != null) 'cursor': _utc(cursor!),
  };
}

/// What the page shows while a dump runs.
class DumpProgress {
  const DumpProgress({
    this.typesDone = 0,
    this.typesTotal = 0,
    this.bytes = 0,
    this.code,
    this.page = 0,
  });

  final int typesDone;
  final int typesTotal;

  /// Bytes of accepted pages so far, over every type.
  final int bytes;

  /// The type being read, such as `0x07`; null before the first request.
  final String? code;

  /// Pages of [code] accepted so far; zero until the first arrives.
  final int page;
}

/// A finished dump: the zip on the phone and what is in it.
class DumpResult {
  const DumpResult({
    required this.zipPath,
    required this.startedAt,
    required this.endedAt,
    required this.types,
    required this.totalBytes,
    required this.zipBytes,
    this.typesOffered,
    this.stop,
  });

  final String zipPath;
  final DateTime startedAt;
  final DateTime endedAt;
  final List<DumpTypeRecord> types;
  final int totalBytes;

  /// The size of the written zip: [totalBytes] after deflate, plus the manifest.
  final int zipBytes;

  /// How many types the strap advertised; null when the list could not be read.
  final int? typesOffered;

  /// Null when the walk reached the end of the plan.
  final DumpStop? stop;

  /// Bytes kept per type that has any.
  Map<String, int> get codeBytes => {
    for (final type in types)
      if (type.bytes > 0) type.code: type.bytes,
  };

  /// Types the walk asked the strap for.
  int get typesRequested =>
      types.where((t) => t.outcome != DumpTypeOutcome.missing).length;

  /// Types read, to the end or not, up to the stop.
  int get typesRead => types
      .where(
        (t) =>
            t.outcome == DumpTypeOutcome.complete ||
            (t.bytes > 0 && t.outcome != DumpTypeOutcome.missing),
      )
      .length;

  /// Types that refused or ended early.
  List<DumpTypeRecord> get cutShort => [
    for (final t in types)
      if (t.outcome == DumpTypeOutcome.refused ||
          t.outcome == DumpTypeOutcome.truncated)
        t,
  ];
}

/// Reads the strap's whole history with the sync's own reader and keeps it in
/// one zip on the phone.
///
/// The dump takes the strap lease for the whole run, so a sync and a dump
/// never overlap. It makes no network call, reads no coverage and writes no
/// cursor, coverage or pending upload: its only output is the zip.
class StrapDumpService {
  StrapDumpService({
    required BandSessionService band,
    required String Function() appVersion,
    StrapYielder? alerts,
    Future<Directory> Function()? documentsDir,
    DateTime Function()? now,
    void Function(String)? log,
  }) : _band = band,
       _appVersion = appVersion,
       _alerts = alerts,
       _documentsDir = documentsDir ?? getApplicationDocumentsDirectory,
       _now = now ?? DateTime.now,
       _log = log;

  final BandSessionService _band;
  final String Function() _appVersion;

  /// Band alerts, which pause while a dump reads.
  final StrapYielder? _alerts;
  final Future<Directory> Function() _documentsDir;
  final DateTime Function() _now;
  final void Function(String)? _log;

  _StopFlag? _active;

  /// Asks the running dump to stop. It ends after the type being read and
  /// still writes the zip with what it has. Does nothing when no dump runs.
  void stop() => _active?.requested = true;

  /// Runs one dump. Throws [BandUnavailable] when the strap is busy with
  /// another operation or cannot be reached, and any error from writing the
  /// zip; in both cases nothing is saved.
  Future<DumpResult> run({void Function(DumpProgress progress)? onProgress}) {
    final flag = _StopFlag();
    _active = flag;
    Future<DumpResult> read() => _band.withLink(
      BandSessionOp.dump,
      (link) => _dump(link, flag, onProgress),
    );
    return (_alerts?.yieldFor(read) ?? read())
        .whenComplete(() {
          if (identical(_active, flag)) _active = null;
        });
  }

  Future<DumpResult> _dump(
    BandLink link,
    _StopFlag flag,
    void Function(DumpProgress)? onProgress,
  ) async {
    final startedAt = _now().toUtc();
    var progress = const DumpProgress();
    void report(DumpProgress next) {
      progress = next;
      onProgress?.call(next);
    }

    final reader = _DumpReader(
      link,
      now: _now,
      isStopped: () => flag.requested,
      onRequest: (code) => report(
        DumpProgress(
          typesDone: progress.typesDone,
          typesTotal: progress.typesTotal,
          bytes: progress.bytes,
          code: strapRecordKey(code),
        ),
      ),
    );
    link.logTap = _log;
    link.onPageAccepted = (code, round, bytes) => report(
      DumpProgress(
        typesDone: progress.typesDone,
        typesTotal: progress.typesTotal,
        bytes: progress.bytes + bytes,
        code: strapRecordKey(code),
        page: round,
      ),
    );

    // Every table type, plus any advertised code the table lacks, until the
    // advertised list is read.
    var toRead = <StrapRecordType>[...strapRecordTypes];
    StrapAdvertisedTypes? advertised;
    // The first-sync plan: no coverage read, every type from the history floor.
    SyncWindowPlan plan = _firstSyncPlan(toRead);
    SyncPayload? payload;
    var disconnected = false;
    try {
      await link.readEndpointList();
      try {
        advertised = await reader.readAdvertisedTypes();
      } catch (_) {
        advertised = null;
      }
      if (advertised != null) {
        toRead = [
          ...strapRecordTypes,
          for (final code in advertised.types.toSet())
            if (strapRecordType(code) == null) StrapRecordType(code, 'Unknown'),
        ];
        plan = _firstSyncPlan(toRead);
      }
      payload = await fetchSession(
        client: reader,
        deviceMac: null,
        plan: plan,
        types: toRead,
        now: _now,
        timeLimit: null,
        onProgress: (done, total, {double typeFraction = 0}) => report(
          DumpProgress(
            typesDone: done,
            typesTotal: total,
            bytes: progress.bytes,
            code: progress.code,
            page: progress.page,
          ),
        ),
        onInterrupted: (partial) => payload = partial,
      );
    } on BandLinkDisconnectedException {
      disconnected = true;
    } finally {
      link.logTap = null;
      link.onPageAccepted = null;
    }

    final stop = _stopOf(payload, disconnected, flag, reader);
    final types = _records(toRead, payload, plan.perTypeSince, reader, stop);
    final endedAt = _now().toUtc();
    final parts = <String, Uint8List>{
      for (final type in toRead)
        if (payload?.rawByCode[type.key] case final raw?) type.rawFileName: raw,
    };
    final probe = payload?.probe ?? link.probeEntries;
    if (probe.isNotEmpty) parts['probe_raw.bin'] = encodeProbePart(probe);
    final totalBytes = parts.values.fold<int>(0, (sum, p) => sum + p.length);

    final manifest = <String, dynamic>{
      'format': 1,
      'mac': (await _band.savedStrapMac())?.toUpperCase(),
      'appVersion': _appVersion(),
      'startedAt': _utc(startedAt),
      'endedAt': _utc(endedAt),
      'plan': 'first-sync',
      'since': _utc(historyStart),
      'batteryPercent': link.batteryPercent,
      'featureBitsVersion': link.featureBits?.version,
      'advertised': advertised == null
          ? null
          : [for (final code in advertised.types.toSet()) strapRecordKey(code)],
      'stop': stop?.toJson(),
      'totalBytes': totalBytes,
      'parts': {for (final part in parts.entries) part.key: part.value.length},
      'types': [for (final type in types) type.toJson()],
    };
    parts['manifest.json'] = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest)),
    );

    final zipPath = await _writeZip(parts, startedAt);
    return DumpResult(
      zipPath: zipPath,
      startedAt: startedAt,
      endedAt: endedAt,
      types: types,
      totalBytes: totalBytes,
      zipBytes: await File(zipPath).length(),
      typesOffered: advertised?.types.toSet().length,
      stop: stop,
    );
  }

  SyncWindowPlan _firstSyncPlan(List<StrapRecordType> types) => SyncWindow.plan(
    coverage: const SyncCoverage(hasData: false, types: {}),
    now: _now(),
    typeKeys: [for (final type in types) type.key],
  );

  DumpStop? _stopOf(
    SyncPayload? payload,
    bool disconnected,
    _StopFlag flag,
    _DumpReader reader,
  ) {
    if (disconnected) {
      final at = reader.lastCode;
      return DumpStop(
        flag.requested
            ? DumpStopReason.userStopped
            : DumpStopReason.disconnected,
        atType: at == null ? null : strapRecordKey(at),
      );
    }
    for (final entry in (payload?.incompleteTypes ?? const {}).entries) {
      if (entry.value == TypeFetchOutcome.fastCharge) {
        return DumpStop(DumpStopReason.fastCharge, atType: entry.key);
      }
    }
    return null;
  }

  List<DumpTypeRecord> _records(
    List<StrapRecordType> toRead,
    SyncPayload? payload,
    Map<String, DateTime> since,
    _DumpReader reader,
    DumpStop? stop,
  ) {
    final entries = <String, DumpEntry>{
      for (final entry in payload?.catalog.chunked ?? const <DumpEntry>[])
        entry.code: entry,
    };
    final records = <DumpTypeRecord>[];
    for (final type in toRead) {
      final entry = entries[type.key];
      final incomplete = payload?.incompleteTypes[type.key];
      final timing = reader.timing[type.code];
      DumpTypeOutcome outcome;
      String? reason;
      if (entry == null) {
        // The walk stopped before this type.
        outcome = DumpTypeOutcome.truncated;
        reason = stop?.reason.name;
      } else if (incomplete != null) {
        final refused =
            incomplete == TypeFetchOutcome.refused ||
            incomplete == TypeFetchOutcome.malformed;
        outcome = refused ? DumpTypeOutcome.refused : DumpTypeOutcome.truncated;
        reason =
            incomplete == TypeFetchOutcome.disconnected &&
                stop?.reason == DumpStopReason.userStopped
            ? DumpStopReason.userStopped.name
            : incomplete.name;
      } else {
        switch (entry.status) {
          case DumpStatus.ok:
          case DumpStatus.empty:
            outcome = DumpTypeOutcome.complete;
          case DumpStatus.rejected:
            outcome = DumpTypeOutcome.refused;
            reason = 'rejected';
          case DumpStatus.unknown:
            outcome = DumpTypeOutcome.missing;
        }
      }
      final raw = payload?.rawByCode[type.key];
      records.add(
        DumpTypeRecord(
          code: type.key,
          label: type.label,
          outcome: outcome,
          reason: reason,
          bytes: raw?.length ?? 0,
          file: raw == null ? null : type.rawFileName,
          since: outcome == DumpTypeOutcome.missing ? null : since[type.key],
          requestedAt: timing?.requestedAt,
          repliedAt: timing?.repliedAt,
          pages: entry?.roundSegments ?? const [],
          cursor: entry?.cursor,
        ),
      );
    }
    return records;
  }

  /// Writes [parts] to a new zip beside the app's other private files, then
  /// removes the zips of earlier dumps. The zip is built off the UI isolate.
  Future<String> _writeZip(Map<String, Uint8List> parts, DateTime at) async {
    final docs = await _documentsDir();
    final dir = Directory(p.join(docs.path, appDocsSubdir, 'dumps'));
    await dir.create(recursive: true);
    final stamp = at.toIso8601String().replaceAll(RegExp(r'[-:.]'), '');
    final path = p.join(dir.path, 'helio_dump_$stamp.zip');
    final partial = '$path.part';
    try {
      await Isolate.run(() => _encodeZip(partial, parts));
      await File(partial).rename(path);
    } catch (_) {
      final unfinished = File(partial);
      if (unfinished.existsSync()) unfinished.deleteSync();
      rethrow;
    }
    await for (final other in dir.list()) {
      if (other is File && other.path != path && other.path.endsWith('.zip')) {
        try {
          await other.delete();
        } on FileSystemException {
          // An old dump that cannot be removed is left; the new one is saved.
        }
      }
    }
    return path;
  }
}

Future<void> _encodeZip(String path, Map<String, Uint8List> parts) async {
  final encoder = ZipFileEncoder()..create(path);
  for (final part in parts.entries) {
    encoder.addArchiveFile(ArchiveFile.bytes(part.key, part.value));
  }
  await encoder.close();
}

String _utc(DateTime time) => time.toUtc().toIso8601String();

class _StopFlag {
  bool requested = false;
}

/// The reader the dump hands to [fetchSession]: the strap link itself, with a
/// note of when each type was asked for and answered, and a stop switch that
/// reads as a dropped link at the next request.
class _DumpReader implements BandLinkPort {
  _DumpReader(
    this._link, {
    required DateTime Function() now,
    required bool Function() isStopped,
    required void Function(int code) onRequest,
  }) : _now = now,
       _isStopped = isStopped,
       _onRequest = onRequest;

  final BandLink _link;
  final DateTime Function() _now;
  final bool Function() _isStopped;
  final void Function(int code) _onRequest;

  /// When each type was first asked for and last answered.
  final Map<int, ({DateTime requestedAt, DateTime repliedAt})> timing = {};

  /// The last type requested, answered or not.
  int? lastCode;

  static final TypeFetchResult _stopped = (
    raw: Uint8List(0),
    expected: 0,
    outcome: TypeFetchOutcome.disconnected,
    roundStart: null,
    roundSegments: const <SyncPageAnchor>[],
  );

  Future<TypeFetchResult> _read(
    int code,
    Future<TypeFetchResult> Function() fetch,
  ) async {
    lastCode = code;
    if (_isStopped()) return _stopped;
    final requestedAt = _now().toUtc();
    _onRequest(code);
    final result = await fetch();
    timing[code] = (
      requestedAt: timing[code]?.requestedAt ?? requestedAt,
      repliedAt: _now().toUtc(),
    );
    return result;
  }

  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) => _read(
    code,
    () => _link.fetchCode(code, since, timeLeft: timeLeft, onCursor: onCursor),
  );

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) => _read(code, () => _link.fetchExchange(code, since, timeLeft: timeLeft));

  @override
  int? get batteryPercent => _link.batteryPercent;

  @override
  List<ProbeEntry> get probeEntries => _link.probeEntries;

  @override
  StrapFeatureBits? get featureBits => _link.featureBits;

  Future<StrapAdvertisedTypes?>? _advertised;

  /// Asked once: the dump reads the list to choose its types, and the fetch
  /// reads it again to gate them.
  @override
  Future<StrapAdvertisedTypes?> readAdvertisedTypes() =>
      _advertised ??= _link.readAdvertisedTypes();

  @override
  bool offersEndpoint(int endpoint) => _link.offersEndpoint(endpoint);

  @override
  Future<int> moduleVersion(int endpoint) => _link.moduleVersion(endpoint);

  @override
  Future<ChannelJobResult> runChannelJob(
    int endpoint,
    int op,
    DateTime since,
  ) async {
    if (_isStopped()) {
      throw const BandLinkDisconnectedException();
    }
    return _link.runChannelJob(endpoint, op, since);
  }

  @override
  List<int> takePushedTypes() => _link.takePushedTypes();
}
