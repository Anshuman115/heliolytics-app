import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload_split.dart';

/// Seeds a local docker backend with one strap dump folder through the real
/// signed `POST /api/ingest`, using the app's own multipart encoder and signer.
///
/// Usage:
///   fvm dart run tool/seed_local_backend.dart \
///     --url http://127.0.0.1:18080 \
///     --key phone.<64 hex> \
///     [--recordings RawData/DUMPP] [--mac AA:BB:CC:DD:EE:FF]
///
/// The dump folder must hold `manifest.json` (written by the strap dump
/// service) and the `<code>_raw.bin` files. Only production record types are
/// uploaded, split into uploads exactly as the sync splits them.
/// `--mac` overrides the manifest MAC and is required only for a manifest
/// without one.
Future<void> main(List<String> args) async {
  final options = _Options.parse(args);
  final error = options.error;
  if (error != null) {
    stderr.writeln(error);
    exitCode = 2;
    return;
  }

  final dir = Directory(options.recordings);
  if (!dir.existsSync()) {
    stderr.writeln('Recordings folder not found: ${options.recordings}');
    exitCode = 2;
    return;
  }
  final manifestFile = File('${dir.path}/manifest.json');
  if (!manifestFile.existsSync()) {
    stderr.writeln(
      'No manifest.json in ${options.recordings}. Dump the strap from the app '
      'and pass the dump folder.',
    );
    exitCode = 2;
    return;
  }

  final manifest =
      jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
  final format = manifest['format'];
  final mac = (options.mac ?? manifest['mac'] as String?)?.toUpperCase();
  final sinceRaw = manifest['since'] as String?;
  final timestampRaw = manifest['timestamp'] as String?;
  final startedRaw = manifest['startedAt'] as String?;
  final endedRaw = manifest['endedAt'] as String?;
  if (mac == null || !_macPattern.hasMatch(mac)) {
    stderr.writeln('manifest.json has no valid strap MAC.');
    exitCode = 2;
    return;
  }
  final newFormat = format == 1;

  final rawByCode = <String, Uint8List>{};
  final entries = <DumpEntry>[];
  final List<ProbeEntry> probe;
  final DateTime startedAt;
  final DateTime endedAt;
  final DateTime seedFrom;
  final DateTime seedTo;
  final int? battery;
  final String sessionStamp;

  if (newFormat) {
    if (sinceRaw == null || startedRaw == null || endedRaw == null) {
      stderr.writeln('manifest.json has no since/startedAt/endedAt window.');
      exitCode = 2;
      return;
    }
    startedAt = DateTime.parse(startedRaw).toUtc();
    endedAt = DateTime.parse(endedRaw).toUtc();
    // The window is reported on the IST calendar, as the old path does.
    seedFrom = istWallClock(DateTime.parse(sinceRaw).toUtc());
    seedTo = istWallClock(endedAt);
    battery = manifest['batteryPercent'] as int?;
    sessionStamp = startedRaw;

    final manifestTypes = <String, Map<String, dynamic>>{
      for (final entry
          in (manifest['types'] as List? ?? const [])
              .whereType<Map<String, dynamic>>())
        if (entry['code'] case final String code) code: entry,
    };
    for (final type in productionRecordTypes) {
      final manifestType = manifestTypes[type.key];
      if (manifestType == null) continue;
      final bytes = manifestType['bytes'];
      final file = manifestType['file'];
      if (bytes is! int || bytes <= 0 || file is! String) continue;
      final part = File('${dir.path}/$file');
      if (!part.existsSync()) continue;
      rawByCode[type.key] = part.readAsBytesSync();
      final pages = [
        for (final page
            in (manifestType['pages'] as List? ?? const [])
                .whereType<Map<String, dynamic>>())
          if (page['roundStart'] case final String roundStart)
            SyncPageAnchor(
              byteOffset: page['byteOffset'] as int? ?? 0,
              roundStart: _istWallClockToUtc(DateTime.parse(roundStart)),
              status: page['status'] as int?,
              size: page['size'] as int?,
              headerTime: switch (page['headerTime']) {
                final String time => DateTime.parse(time).toUtc(),
                _ => null,
              },
              tzQuarterHours: page['tzQuarterHours'] as int?,
              expansionHex: page['expansionHex'] as String?,
              compressed: page['compressed'] as bool?,
              wireSize: page['wireSize'] as int?,
            ),
      ];
      entries.add(
        DumpEntry(
          code: type.key,
          status: _dumpStatusFor(manifestType['outcome']),
          samples: 0,
          bytes: bytes,
          file: file,
          roundStart:
              type.layout == RecordLayout.roundRelative && pages.isNotEmpty
              ? pages.first.roundStart
              : null,
          roundSegments: pages,
          cursor: switch (manifestType['cursor']) {
            final String cursor => DateTime.parse(cursor).toUtc(),
            _ => null,
          },
        ),
      );
    }

    final probeFile = File('${dir.path}/probe_raw.bin');
    probe = probeFile.existsSync()
        ? decodeProbePart(probeFile.readAsBytesSync())
        : const [];
  } else {
    if (sinceRaw == null || timestampRaw == null) {
      stderr.writeln('manifest.json has no since/timestamp window.');
      exitCode = 2;
      return;
    }
    final sinceWall = DateTime.parse(sinceRaw);
    final stampWall = DateTime.parse(timestampRaw);
    startedAt = _istWallClockToUtc(sinceWall);
    endedAt = _istWallClockToUtc(stampWall);
    // The catalog anchor must be a whole minute; the dump start has seconds.
    final roundStartAt = DateTime.utc(
      sinceWall.year,
      sinceWall.month,
      sinceWall.day,
      sinceWall.hour,
      sinceWall.minute,
    ).subtract(const Duration(seconds: istOffsetSec));
    seedFrom = sinceWall;
    seedTo = stampWall;
    battery = manifest['battery'] as int?;
    sessionStamp = timestampRaw;
    probe = const [];

    for (final type in productionRecordTypes) {
      final file = File('${dir.path}/${type.rawFileName}');
      if (!file.existsSync()) continue;
      final raw = file.readAsBytesSync();
      if (raw.isEmpty) continue;
      rawByCode[type.key] = raw;
      entries.add(
        DumpEntry(
          code: type.key,
          status: DumpStatus.ok,
          samples: 0,
          bytes: raw.length,
          file: type.rawFileName,
          // Minute types carry no timestamps of their own; the catalog anchor
          // is the dump's fetch start, rounded down to a whole minute.
          roundStart: type.layout == RecordLayout.roundRelative
              ? roundStartAt
              : null,
        ),
      );
    }
  }
  if (rawByCode.isEmpty) {
    stderr.writeln(
      'No production recording files in ${options.recordings}. '
      'Wrong folder, or a Zepp export instead of a strap dump.',
    );
    exitCode = 2;
    return;
  }

  final sessionId = _sessionIdFor(mac, sessionStamp);
  final payload = SyncPayload(
    session: Session(
      sessionId: sessionId,
      startedAt: startedAt,
      endedAt: endedAt,
      deviceMac: mac,
      batteryPercent: battery,
    ),
    catalog: SessionCatalog(chunked: List.unmodifiable(entries)),
    rawByCode: Map.unmodifiable(rawByCode),
    probe: probe,
  );

  // Split and send exactly as the sync does (ticket 145 compares the two).
  final encoder = IngestRequestEncoder();
  final parts = splitForUpload(
    payload,
    budgetBytes: encoder.uploadBudget,
    largeBudgetBytes: encoder.largeUploadBudget,
  );
  final key = ApiKey.parsePhone(options.apiKey);

  stdout.writeln(
    'Seeding ${rawByCode.length} types in ${parts.length} upload(s) '
    'as session $sessionId',
  );
  if (newFormat) {
    for (final entry in entries) {
      stdout.writeln(
        'type ${entry.code} ${entry.status.name} ${entry.bytes} '
        'pages=${entry.roundSegments.length}',
      );
    }
  }
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(minutes: 5),
      receiveTimeout: const Duration(minutes: 2),
      validateStatus: (_) => true,
    ),
  );
  for (final (index, part) in parts.indexed) {
    final encoded = await encoder.encode(part);
    final request = SignedRequest(
      method: 'POST',
      uri: options.origin.resolve('/api/ingest'),
      body: encoded.body,
      contentType: encoded.contentType,
    );
    final headers = RequestSigner().authHeaders(key: key, request: request);
    final response = await dio.requestUri<dynamic>(
      request.uri,
      data: encoded.body,
      options: Options(
        method: 'POST',
        headers: {
          ...headers,
          Headers.contentLengthHeader: '${encoded.body.length}',
          Headers.contentTypeHeader: encoded.contentType,
        },
        followRedirects: false,
        responseType: ResponseType.plain,
      ),
    );
    final status = response.statusCode;
    final body = response.data is String
        ? response.data as String
        : jsonEncode(response.data);
    if (status != 200) {
      stderr
        ..writeln(
          'POST /api/ingest (upload ${index + 1}/${parts.length}) failed '
          'with HTTP $status',
        )
        ..writeln(body);
      exitCode = 1;
      return;
    }

    final result = IngestResult.fromJson(
      jsonDecode(body) as Map<String, dynamic>,
      expectedSessionId: encoded.sessionId,
    );
    final statuses = <String, int>{};
    for (final type in result.types.values) {
      statuses.update(type.status.wire, (n) => n + 1, ifAbsent: () => 1);
    }
    stdout
      ..writeln(
        'Upload ${index + 1}/${parts.length} (${encoded.body.length} bytes, '
        'session ${encoded.sessionId}): '
        '${result.complete ? 'complete' : 'partial'}: '
        '${statuses.entries.map((e) => '${e.value} ${e.key}').join(', ')}',
      )
      ..writeln('Dropped rows: ${result.droppedRows}');
    if (newFormat) {
      for (final type in result.types.values) {
        stdout.writeln(
          'ingest ${type.code} ${type.status.wire} '
          'rows=${type.rows} dropped=${type.dropped}',
        );
      }
    }
    for (final warning in result.warnings) {
      stdout.writeln('warning: $warning');
    }
  }
  stdout
    ..writeln('seed-session=$sessionId')
    ..writeln('seed-from=${dayKeyFor(seedFrom)}')
    ..writeln('seed-to=${dayKeyFor(seedTo)}');
}

final RegExp _macPattern = RegExp(r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$');

/// Dump outcome to the catalog status the sync fetcher uses: a truncated
/// transfer stores no mark, so it is unknown.
DumpStatus _dumpStatusFor(Object? outcome) => switch (outcome) {
  'complete' => DumpStatus.ok,
  'refused' => DumpStatus.rejected,
  _ => DumpStatus.unknown,
};

/// The dump manifest is written in the phone's IST wall clock, and catalog
/// round starts are sent the same way. Convert to the UTC instant it names.
DateTime _istWallClockToUtc(DateTime wall) => DateTime.utc(
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
  wall.second,
  wall.millisecond,
  wall.microsecond,
).subtract(const Duration(seconds: istOffsetSec));

/// Stable for one dump folder, so re-seeding the same folder is a retry of the
/// same session rather than a second copy.
String _sessionIdFor(String mac, String timestamp) {
  final digits = timestamp.replaceAll(RegExp(r'[^0-9]'), '');
  return 'local-${mac.replaceAll(':', '')}-$digits';
}

class _Options {
  _Options({
    required this.origin,
    required this.apiKey,
    required this.recordings,
    this.mac,
  });

  final Uri origin;
  final String apiKey;
  final String recordings;
  final String? mac;

  String? get error {
    if (!_loopback(origin)) {
      return 'The backend URL must be a loopback http origin: $origin';
    }
    final keyError = ApiKey.validatePhone(apiKey);
    if (keyError != null) return 'The phone API key is invalid: $keyError';
    return null;
  }

  static bool _loopback(Uri uri) =>
      uri.scheme == 'http' &&
      const {'127.0.0.1', 'localhost', '::1'}.contains(uri.host);

  static _Options parse(List<String> args) {
    String? url = Platform.environment['HELIOLYTICS_TEST_API_URL'];
    String? key = Platform.environment['HELIOLYTICS_PHONE_API_KEY'];
    String? mac;
    var recordings = 'RawData/DUMPP';
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      String? value() => i + 1 < args.length ? args[++i] : null;
      switch (arg) {
        case '--url':
          url = value();
        case '--key':
          key = value();
        case '--recordings':
          recordings = value() ?? recordings;
        case '--mac':
          mac = value();
        default:
          stderr.writeln('Unknown argument: $arg');
      }
    }
    final origin = Uri.tryParse(url ?? '');
    return _Options(
      origin: origin ?? Uri(),
      apiKey: key ?? '',
      recordings: recordings,
      mac: mac,
    );
  }
}
