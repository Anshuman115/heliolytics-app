import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/update_check_storage.dart';

import '../../../support/github_release.dart';
import '../../../support/memory_settings.dart';

/// A real HTTP server, so the test sees every header the service sends.
void main() {
  late HttpServer server;
  late SettingsStore settings;
  late List<HttpRequest> requests;
  var status = 200;
  var body = '';
  var now = DateTime.utc(2026, 12, 12, 9);

  setUp(() async {
    settings = await openMemorySettings();
    requests = [];
    status = 200;
    body = jsonEncode(githubRelease());
    now = DateTime.utc(2026, 12, 12, 9);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests.add(request);
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.binary
        ..write(body)
        ..close();
    });
  });

  tearDown(() => server.close(force: true));

  ReleaseService service({String installed = '1.0.5', bool enabled = true}) =>
      ReleaseService(
        storage: UpdateCheckStorage(settings),
        version: AppVersionService()..version.value = installed,
        baseUrl: 'http://127.0.0.1:${server.port}',
        abi: () async => 'arm64-v8a',
        now: () => now,
        enabled: enabled,
      );

  test('reads the newest release and keeps it across restarts', () async {
    final releases = service();

    expect(await releases.check(), isNull);

    expect(releases.availableVersion, '1.0.6');
    expect(releases.lastCheckedAt, now);
    expect(service().availableVersion, '1.0.6');
    expect(service(installed: '1.0.6').availableVersion, isNull);
  });

  test('sends no token, cookie or user data to GitHub', () async {
    await service().check();

    final request = requests.single;
    expect(request.uri.toString(), ReleaseService.latestPath);
    expect(request.method, 'GET');
    for (final header in ['authorization', 'cookie', 'x-api-key']) {
      expect(request.headers[header], isNull);
    }
  });

  for (final (code, reply, failure) in [
    (403, '{"message":"rate limit"}', ReleaseCheckFailure.rateLimited),
    (429, '', ReleaseCheckFailure.rateLimited),
    (404, '{"message":"Not Found"}', ReleaseCheckFailure.unreadable),
    (500, '', ReleaseCheckFailure.unreadable),
    (200, '<html>', ReleaseCheckFailure.unreadable),
    (200, '{"tag_name": 3}', ReleaseCheckFailure.unreadable),
    (200, '{broken', ReleaseCheckFailure.unreadable),
  ]) {
    test('$code "$reply" is ${failure.name} and keeps the release', () async {
      final releases = service();
      await releases.check();
      status = code;
      body = reply;

      expect(await releases.check(), failure);

      expect(releases.availableVersion, '1.0.6');
    });
  }

  test('no reply is offline', () async {
    final releases = service();
    await server.close(force: true);

    expect(await releases.check(), ReleaseCheckFailure.offline);
    expect(releases.lastCheckedAt, isNull);
  });

  test('the automatic check asks once a day', () async {
    await service().checkIfDue();
    now = now.add(const Duration(hours: 23));
    await service().checkIfDue();
    expect(requests, hasLength(1));

    now = now.add(const Duration(hours: 1));
    await service().checkIfDue();
    expect(requests, hasLength(2));
  });

  test('a rate limited try counts for the day', () async {
    status = 403;
    await service().checkIfDue();
    await service().checkIfDue();

    expect(requests, hasLength(1));
  });

  test('a try with no reply does not count for the day', () async {
    final releases = service();
    await server.close(force: true);
    await releases.checkIfDue();

    expect(UpdateCheckStorage(settings).lastTriedAt, isNull);
  });

  test('two checks at once ask once', () async {
    final releases = service();

    await Future.wait([releases.check(), releases.check()]);

    expect(requests, hasLength(1));
  });

  test('a disabled service sends nothing', () async {
    await service(enabled: false).check();

    expect(requests, isEmpty);
  });
}
