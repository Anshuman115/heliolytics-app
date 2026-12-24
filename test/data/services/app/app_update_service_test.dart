import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ota_update/ota_update.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';

class _MockOta extends Mock implements OtaUpdate {}

void main() {
  late _MockOta ota;
  late Directory support;
  late File apk;

  const release = AppRelease(
    version: '1.0.6',
    apkUrl: 'https://example.invalid/heliolytics-arm64.apk',
    sizeBytes: 10,
    sha256: 'abc',
  );

  setUp(() {
    ota = _MockOta();
    support = Directory.systemTemp.createTempSync('update');
    apk = File(
      '${support.path}/${AppUpdateService.folder}/${AppUpdateService.fileName}',
    )..createSync(recursive: true);
  });

  tearDown(() {
    if (support.existsSync()) support.deleteSync(recursive: true);
  });

  AppUpdateService service() => AppUpdateService(
    ota: () => ota,
    supportDirectory: () async => support,
  );

  void replies(List<OtaEvent> events) {
    when(
      () => ota.execute(
        any(),
        destinationFilename: any(named: 'destinationFilename'),
        sha256checksum: any(named: 'sha256checksum'),
        usePackageInstaller: any(named: 'usePackageInstaller'),
      ),
    ).thenAnswer((_) => Stream.fromIterable(events));
  }

  test('asks for the checked download and the package installer', () async {
    replies([
      OtaEvent(OtaStatus.DOWNLOADING, '40'),
      OtaEvent(OtaStatus.INSTALLING, 'Installation started'),
    ]);

    final events = await service().install(release).toList();

    expect(events.first.progress, 0.4);
    expect(events.last.step, UpdateStep.installing);
    expect(apk.existsSync(), isTrue);
    verify(
      () => ota.execute(
        release.apkUrl!,
        destinationFilename: AppUpdateService.fileName,
        sha256checksum: 'abc',
        usePackageInstaller: true,
      ),
    ).called(1);
  });

  for (final (status, message, failure) in [
    (OtaStatus.CHECKSUM_ERROR, 'Checksum verification failed',
        UpdateFailure.checksum),
    (OtaStatus.DOWNLOAD_ERROR, 'unexpected end of stream',
        UpdateFailure.download),
    (OtaStatus.DOWNLOAD_ERROR, 'write failed: ENOSPC (No space left on device)',
        UpdateFailure.noSpace),
    (OtaStatus.ALREADY_RUNNING_ERROR,
        'INSTALL_FAILED_UPDATE_INCOMPATIBLE: signatures do not match',
        UpdateFailure.signature),
    (OtaStatus.ALREADY_RUNNING_ERROR, 'INSTALL_FAILED_INSUFFICIENT_STORAGE',
        UpdateFailure.noSpace),
    (OtaStatus.ALREADY_RUNNING_ERROR, 'INSTALL_FAILED_VERSION_DOWNGRADE',
        UpdateFailure.install),
    (OtaStatus.INTERNAL_ERROR, 'boom', UpdateFailure.download),
  ]) {
    test('${status.name} "$message" is ${failure.name}, deleted', () async {
      replies([OtaEvent(status, message)]);

      final events = await service().install(release).toList();

      expect(events.single.failure, failure);
      expect(apk.existsSync(), isFalse);
    });
  }

  test("Cancel on Android's dialog is quiet, not a failure", () async {
    // The name the plugin gives its native INSTALLATION_ERROR.
    replies([
      OtaEvent(
        OtaStatus.ALREADY_RUNNING_ERROR,
        'INSTALL_FAILED_ABORTED: User rejected permissions',
      ),
    ]);

    final events = await service().install(release).toList();

    expect(events.single.step, UpdateStep.cancelled);
    expect(events.single.failure, isNull);
  });

  test('a download already running is stopped and reported', () async {
    when(ota.cancel).thenAnswer((_) async {});
    replies([OtaEvent(OtaStatus.INSTALLATION_ERROR, 'already running')]);

    final events = await service().install(release).toList();

    expect(events.single.failure, UpdateFailure.busy);
    verify(ota.cancel).called(1);
  });

  test('cancel stops the download and deletes the partial file', () async {
    when(ota.cancel).thenAnswer((_) async {});

    await service().cancel();

    verify(ota.cancel).called(1);
    expect(apk.existsSync(), isFalse);
  });

  test('clear deletes a left over download and accepts none', () async {
    final updates = service();

    await updates.clear();
    await updates.clear();

    expect(apk.existsSync(), isFalse);
  });
}
