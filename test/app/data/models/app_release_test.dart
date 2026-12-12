import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/app_release.dart';

Map<String, dynamic> _fixture() =>
    jsonDecode(
          File(
            'assets/fixtures/routes/releases-latest.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  group('AppRelease', () {
    test('parses the fixture with its notes and APK details', () {
      final release = AppRelease.fromJson(_fixture());

      expect(release.version, '1.9.2');
      expect(release.notes, ['Fix sleep editing', 'Faster sync']);
      expect(release.apkUrl, 'https://example.invalid/app-1.9.2.apk');
      expect(release.sizeBytes, 24300000);
      expect(release.sha256, hasLength(64));
      expect(release.signingCert, 'sha256:11aa22bb33cc');
      expect(release.hasApk, isTrue);
      expect(release.isVerifiable, isTrue);
    });

    test('a release without an APK has nothing to download', () {
      final release = AppRelease.fromJson({'version': '1.9.2'});

      expect(release.notes, isEmpty);
      expect(release.apkUrl, isNull);
      expect(release.hasApk, isFalse);
      expect(release.isVerifiable, isFalse);
    });

    test('an APK without a checksum or certificate is not verifiable', () {
      final release = AppRelease.fromJson({
        'version': '1.9.2',
        'apkUrl': 'https://example.invalid/app.apk',
        'sha256': 'aa',
      });

      expect(release.hasApk, isTrue);
      expect(release.isVerifiable, isFalse);
    });

    test('round trips the fixture without losing a key', () {
      final release = AppRelease.fromJson(_fixture());

      expect(AppRelease.fromJson(release.toJson()).toJson(), release.toJson());
    });
  });
}
