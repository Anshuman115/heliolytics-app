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
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

/// Seeds a local docker backend with one strap dump folder through the real
/// signed `POST /api/ingest`, using the app's own multipart encoder and signer.
///
/// Usage:
///   fvm dart run tool/seed_local_backend.dart \
///     --url http://127.0.0.1:18080 \
///     --key phone.<64 hex> \
///     [--recordings RawData/DUMPP]
///
/// The dump folder must hold `manifest.json` (written by the strap dump
/// service) and the `<code>_raw.bin` files. Only production record types are
/// uploaded, so the git-ignored debug log (0x07) never enters the body.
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
  final mac = (manifest['mac'] as String?)?.toUpperCase();
  final sinceRaw = manifest['since'] as String?;
  final timestampRaw = manifest['timestamp'] as String?;
  if (mac == null || !_macPattern.hasMatch(mac)) {
    stderr.writeln('manifest.json has no valid strap MAC.');
    exitCode = 2;
    return;
  }
  if (sinceRaw == null || timestampRaw == null) {
    stderr.writeln('manifest.json has no since/timestamp window.');
    exitCode = 2;
    return;
  }
  final sinceWall = DateTime.parse(sinceRaw);
  final stampWall = DateTime.parse(timestampRaw);
  final startedAt = _istWallClockToUtc(sinceWall);
  final endedAt = _istWallClockToUtc(stampWall);
  // The catalog anchor must be a whole minute; the dump start has seconds.
  final roundStartAt = DateTime.utc(
    sinceWall.year,
    sinceWall.month,
    sinceWall.day,
    sinceWall.hour,
    sinceWall.minute,
  ).subtract(const Duration(seconds: istOffsetSec));
  final battery = manifest['battery'] as int?;

  final rawByCode = <String, Uint8List>{};
  final entries = <DumpEntry>[];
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
  if (rawByCode.isEmpty) {
    stderr.writeln(
      'No production recording files in ${options.recordings}. '
      'Wrong folder, or a Zepp export instead of a strap dump.',
    );
    exitCode = 2;
    return;
  }

  final sessionId = _sessionIdFor(mac, timestampRaw);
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
  );

  final encoded = await IngestRequestEncoder().encode(payload);
  final key = ApiKey.parsePhone(options.apiKey);
  final request = SignedRequest(
    method: 'POST',
    uri: options.origin.resolve('/api/ingest'),
    body: encoded.body,
    contentType: encoded.contentType,
  );
  final headers = RequestSigner().authHeaders(key: key, request: request);

  stdout.writeln(
    'Seeding ${rawByCode.length} types (${encoded.body.length} bytes) '
    'as session $sessionId',
  );
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(minutes: 5),
      receiveTimeout: const Duration(minutes: 2),
      validateStatus: (_) => true,
    ),
  );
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
      ..writeln('POST /api/ingest failed with HTTP $status')
      ..writeln(body);
    exitCode = 1;
    return;
  }

  final result = IngestResult.fromJson(
    jsonDecode(body) as Map<String, dynamic>,
    expectedSessionId: sessionId,
  );
  final statuses = <String, int>{};
  for (final type in result.types.values) {
    statuses.update(type.status.wire, (n) => n + 1, ifAbsent: () => 1);
  }
  stdout
    ..writeln(
      'Ingest ${result.complete ? 'complete' : 'partial'}: '
      '${statuses.entries.map((e) => '${e.value} ${e.key}').join(', ')}',
    )
    ..writeln('Dropped rows: ${result.droppedRows}')
    ..writeln('seed-session=$sessionId')
    ..writeln('seed-from=${dayKeyFor(sinceWall)}')
    ..writeln('seed-to=${dayKeyFor(stampWall)}');
  for (final warning in result.warnings) {
    stdout.writeln('warning: $warning');
  }
}

final RegExp _macPattern = RegExp(r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$');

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
  });

  final Uri origin;
  final String apiKey;
  final String recordings;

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
        default:
          stderr.writeln('Unknown argument: $arg');
      }
    }
    final origin = Uri.tryParse(url ?? '');
    return _Options(
      origin: origin ?? Uri(),
      apiKey: key ?? '',
      recordings: recordings,
    );
  }
}
