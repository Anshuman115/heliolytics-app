import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/app_release.dart';

import '../../support/github_release.dart';

void main() {
  group('isNewerThan', () {
    bool newer(String release, String installed) =>
        AppRelease(version: release).isNewerThan(installed);

    test('compares the parts as numbers', () {
      expect(newer('1.0.10', '1.0.9'), isTrue);
      expect(newer('1.0.9', '1.0.10'), isFalse);
      expect(newer('v1.10.0', '1.9.9'), isTrue);
    });

    test('never offers an equal or older version', () {
      expect(newer('1.0.5', '1.0.5'), isFalse);
      expect(newer('1.0.4', '1.0.5'), isFalse);
    });

    test('an unreadable version is not an update', () {
      expect(newer('next', '1.0.5'), isFalse);
      expect(newer('1.0.6', ''), isFalse);
    });
  });

  group('fromGitHub', () {
    test('picks the APK for the phone', () {
      final json = githubRelease();
      final arm64 = AppRelease.fromGitHub(json, abi: 'arm64-v8a')!;
      final arm32 = AppRelease.fromGitHub(json, abi: 'armeabi-v7a')!;

      expect(arm64.version, '1.0.6');
      expect(arm64.apkUrl, endsWith('/heliolytics-arm64.apk'));
      expect(arm64.sha256, 'a' * 64);
      expect(arm64.sizeBytes, 29000000);
      expect(arm32.apkUrl, endsWith('/heliolytics-arm32.apk'));
      expect(arm32.sha256, 'b' * 64);
      expect(arm64.canInstall, isTrue);
    });

    test('a phone with no matching APK gets the page only', () {
      final release = AppRelease.fromGitHub(githubRelease(), abi: 'x86_64')!;

      expect(release.canInstall, isFalse);
      expect(release.apkUrl, isNull);
      expect(release.pageUrl, endsWith('/v1.0.6'));
    });

    test('an APK without a digest is not installable', () {
      final release = AppRelease.fromGitHub(
        githubRelease(digest: null),
        abi: 'arm64-v8a',
      )!;

      expect(release.canInstall, isFalse);
    });

    test('drafts and prereleases are ignored', () {
      for (final json in [
        githubRelease(draft: true),
        githubRelease(prerelease: true),
      ]) {
        expect(AppRelease.fromGitHub(json, abi: 'arm64-v8a'), isNull);
      }
    });

    test('a reply that is no release throws', () {
      expect(
        () => AppRelease.fromGitHub({'message': 'Not Found'}, abi: null),
        throwsA(isA<Object>()),
      );
      expect(
        () => AppRelease.fromGitHub(githubRelease(tag: 'nightly'), abi: null),
        throwsFormatException,
      );
    });

    test('the notes come out as plain lines', () {
      final release = AppRelease.fromGitHub(githubRelease(), abi: 'arm64-v8a')!;

      expect(release.notes, ['Faster sync', 'Fix the sleep page']);
    });

    test('survives a round trip', () {
      final release = AppRelease.fromGitHub(githubRelease(), abi: 'arm64-v8a')!;

      expect(AppRelease.fromJson(release.toJson()).toJson(), release.toJson());
    });
  });
}
