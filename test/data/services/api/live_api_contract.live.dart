// Explicit-path live suite; every test fails, never skips, without the defines:
// flutter test test/data/services/api/live_api_contract.live.dart \
//   --dart-define=HELIOLYTICS_TEST_API_URL=... --dart-define=HELIOLYTICS_TEST_PASSWORD=...
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/data/services/sync/session.dart';
import 'package:heliolytics/data/services/sync/session_catalog.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_service.dart';

const _url = String.fromEnvironment('HELIOLYTICS_TEST_API_URL');
const _password = String.fromEnvironment('HELIOLYTICS_TEST_PASSWORD');

String? _prerequisiteError() {
  final uri = Uri.tryParse(_url);
  if (uri == null || uri.host.isEmpty) {
    return 'HELIOLYTICS_TEST_API_URL is not a valid URL.';
  }
  if (!const {'127.0.0.1', 'localhost', '::1'}.contains(uri.host)) {
    return 'The live suite runs only against a loopback API URL.';
  }
  if (_password.isEmpty) return 'HELIOLYTICS_TEST_PASSWORD is required.';
  return null;
}

void main() {
  final prerequisite = _prerequisiteError();
  if (prerequisite != null) {
    test('live prerequisites', () => fail(prerequisite));
    return;
  }

  const policy = ApiEndpointPolicy.development;
  final server = ServerConnection();
  final signIn = ServerSignIn(
    server,
    deviceName: () async => 'Live contract',
    policy: policy,
  );
  final sync = SyncService(server, policy: policy);

  setUp(() async {
    await signIn.signIn(await signIn.check(_url), _password);
  });

  test('a wrong password is refused by name', () async {
    await expectLater(
      signIn.signIn(Uri.parse(_url), 'not the password'),
      throwsA(
        isA<ServerSignInException>().having(
          (e) => e.message,
          'message',
          'Wrong password.',
        ),
      ),
    );
    expect(server.status.value, ServerStatus.signedIn);
  });

  test('coverage reads with the token', () async {
    final coverage = await sync.fetchCoverage();
    expect(coverage.types.keys.toSet(), containsAll(['0x01', '0x25', '0x48']));
  });

  test('a profile PUT returns 204', () async {
    final profile = UserProfile(
      name: 'Live Contract',
      birthDate: DateTime(1990, 5, 17),
      sex: UserProfile.female,
      heightCm: 168,
      weightKg: 61.5,
    );
    final response = await sync.send(
      await sync.buildJsonPut('/api/profile', profile.toWireJson()),
    );
    expect(response.statusCode, 204);
  });

  test('a new sign-in ends the old one and keeps the server ID', () async {
    final account = server.account;
    final oldToken = server.token!;

    await signIn.signIn(Uri.parse(_url), _password);

    expect(server.account, account);
    final old = ServerConnection(
      origin: Uri.parse(_url),
      serverId: account,
      token: oldToken,
    );
    // The old token is ended in the background.
    for (var i = 0; i < 50; i++) {
      try {
        await SyncService(old, policy: policy).fetchCoverage();
      } on ApiException catch (e) {
        expect(e.type, ApiFailureType.unauthorized);
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(old.status.value, ServerStatus.signedOut);
  });

  test('a catalog whose session id differs is rejected atomically', () async {
    final before = await sync.fetchCoverage();
    final (:body, :contentType) = await _mismatchedIngest();

    final response = await sync.send(
      await sync.buildMultipart(
        SyncService.ingestPath,
        body: body,
        contentType: contentType,
      ),
    );

    expect(response.statusCode, 422);
    expect(response.data.toString(), contains('invalid_catalog'));
    final after = await sync.fetchCoverage();
    expect(after.lastIngestAt, before.lastIngestAt);
  });
}

/// One upload whose catalog names another session than its session part.
Future<({Uint8List body, String contentType})> _mismatchedIngest() async {
  final start = DateTime.now().toUtc().subtract(const Duration(hours: 1));
  const sessionId = 'live-contract-session';
  final encoded = await IngestRequestEncoder().encode(
    SyncPayload(
      session: Session(
        sessionId: sessionId,
        startedAt: start,
        endedAt: start.add(const Duration(minutes: 5)),
        deviceMac: '02:00:00:00:00:01',
      ),
      catalog: const SessionCatalog(chunked: []),
      rawByCode: {
        '0x25': Uint8List.fromList([0x02, 0x00, 0x01]),
      },
    ),
  );
  // The catalog is the second part, so its id is the last occurrence.
  final text = latin1.decode(encoded.body);
  const marker = '"sessionId":"$sessionId"';
  final at = text.lastIndexOf(marker);
  return (
    body: latin1.encode(
      text.replaceRange(
        at,
        at + marker.length,
        '"sessionId":"other-session-id"',
      ),
    ),
    contentType: encoded.contentType,
  );
}
