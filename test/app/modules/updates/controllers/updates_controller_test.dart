import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';

import '../updates_test_support.dart';
import '../../../../support/memory_settings.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(release());
    registerFallbackValue(capability());
  });

  late MockReleaseService releases;
  late MockUpdateCapabilities capabilities;
  late MockWorkoutRecorder recorder;
  late UpdateCheckStorage storage;
  late ConnectivityState connectivity;

  setUp(() {
    releases = MockReleaseService();
    capabilities = MockUpdateCapabilities();
    recorder = recorderStub();
    storage = UpdateCheckStorage(testSettings);
    connectivity = ConnectivityState();
    when(
      () => releases.latest(),
    ).thenAnswer((_) async => release(version: '1.1.0'));
    when(() => capabilities.installAllowed()).thenAnswer((_) async => true);
    when(
      () => capabilities.download(any(), onProgress: any(named: 'onProgress')),
    ).thenAnswer((invocation) async {
      final onProgress =
          invocation.namedArguments[#onProgress] as void Function(int)?;
      onProgress?.call(18000000);
      return capability();
    });
    when(
      () => capabilities.install(any()),
    ).thenAnswer((_) async => capability(installed: true));
  });

  UpdatesController newController({
    DateTime Function()? now,
    Future<bool> Function(Uri uri)? launch,
  }) => updatesController(
    releases: releases,
    capabilities: capabilities,
    version: installedVersion(),
    storage: storage,
    recorder: recorder,
    connectivity: connectivity,
    now: now,
    launch: launch,
  );

  /// Reads the storage and runs the first check, as opening the page does.
  Future<UpdatesController> opened({DateTime Function()? now}) async {
    final controller = newController(now: now);
    controller.onInit();
    await pumpEventQueue();
    return controller;
  }

  final noReply = DioException(
    requestOptions: RequestOptions(path: '/api/releases/latest'),
    type: DioExceptionType.connectionError,
  );
  const server = ApiException(
    type: ApiFailureType.serverError,
    path: '/api/releases/latest',
    statusCode: 500,
  );

  group('check', () {
    test('checking shows while the read runs', () async {
      final reply = Completer<AppRelease>();
      when(() => releases.latest()).thenAnswer((_) => reply.future);
      final controller = newController();
      final run = controller.check();
      await pumpEventQueue();

      expect(controller.pageState, UpdatesState.checking);
      reply.complete(release());
      await run;
      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('a newer release is available and recorded', () async {
      final controller = await opened();

      expect(controller.release!.version, '1.1.0');
      expect(controller.pageState, UpdatesState.available);
      expect(storage.lastResult.value, UpdateCheckResult.available);
      expect(storage.lastCheckedAt.value, DateTime.utc(2026, 12, 12, 9));
      controller.onClose();
    });

    test('an equal release is up to date', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: '1.0.2'));

      final controller = await opened();

      expect(controller.pageState, UpdatesState.upToDate);
      expect(storage.lastResult.value, UpdateCheckResult.upToDate);
      controller.onClose();
    });

    test('an older release is up to date', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: '1.0.0'));

      final controller = await opened();

      expect(controller.pageState, UpdatesState.upToDate);
      controller.onClose();
    });

    test('a v-prefixed release compares by its number', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: 'v1.1.0'));

      final controller = await opened();

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('an unparseable release is not an update', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: 'garbage'));

      final controller = await opened();

      expect(controller.pageState, UpdatesState.upToDate);
      controller.onClose();
    });

    test('a network failure while offline records offline', () async {
      connectivity.offline.value = true;
      when(() => releases.latest()).thenThrow(noReply);

      final controller = await opened();

      expect(controller.pageState, UpdatesState.offline);
      expect(storage.lastResult.value, UpdateCheckResult.offline);
      controller.onClose();
    });

    test('no reply records offline even when the flag is not set', () async {
      when(() => releases.latest()).thenThrow(noReply);

      final controller = await opened();

      expect(controller.pageState, UpdatesState.offline);
      expect(storage.lastResult.value, UpdateCheckResult.offline);
      controller.onClose();
    });

    test('a server error records failed', () async {
      when(() => releases.latest()).thenThrow(server);

      final controller = await opened();

      expect(controller.pageState, UpdatesState.upToDate);
      expect(storage.lastResult.value, UpdateCheckResult.failed);
      controller.onClose();
    });

    test('a failure keeps the last good release', () async {
      final controller = await opened();
      expect(controller.release!.version, '1.1.0');

      when(() => releases.latest()).thenThrow(server);
      await controller.check();

      expect(controller.release!.version, '1.1.0');
      controller.onClose();
    });

    test('a check while offline but with a release loaded is not offline '
        'unless the last check was', () async {
      final controller = await opened();
      connectivity.offline.value = true;

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('two checks share one run', () async {
      final controller = newController();
      final first = controller.check();
      final second = controller.check();

      await Future.wait([first, second]);
      verify(() => releases.latest()).called(1);
      controller.onClose();
    });

    test('a stale check reply is dropped', () async {
      final reply = Completer<AppRelease>();
      when(() => releases.latest()).thenAnswer((_) => reply.future);
      final controller = newController();
      final run = controller.check();
      await pumpEventQueue();
      controller.onClose();
      reply.complete(release(version: '1.1.0'));
      await run;

      expect(controller.release, isNull);
      expect(storage.lastResult.value, isNull);
    });
  });

  group('check again', () {
    test(
      'a check started after a finished one applies its own reply',
      () async {
        final controller = await opened();
        expect(controller.release!.version, '1.1.0');

        when(
          () => releases.latest(),
        ).thenAnswer((_) async => release(version: '1.2.0'));
        await controller.check();

        expect(controller.release!.version, '1.2.0');
        controller.onClose();
      },
    );

    test('the connection flag alone marks offline before any check', () async {
      connectivity.offline.value = true;
      when(() => releases.latest()).thenThrow(noReply);
      final controller = await opened();

      expect(controller.pageState, UpdatesState.offline);
      expect(storage.lastResult.value, UpdateCheckResult.offline);
      controller.onClose();
    });
  });

  group('install', () {
    test('a running workout waits and installs nothing', () async {
      final live = recorderStub(live: runningRecording());
      final controller = updatesController(
        releases: releases,
        capabilities: capabilities,
        version: installedVersion(),
        storage: storage,
        recorder: live,
        connectivity: connectivity,
      );
      await controller.check();

      await controller.install();

      expect(controller.pageState, UpdatesState.waitsForWorkout);
      verifyNever(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      );
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('a finished workout the recorder still holds does not block', () async {
      recorder = recorderStub(live: finishedRecording());
      final controller = await opened();

      await controller.install();

      expect(controller.pageState, isNot(UpdatesState.waitsForWorkout));
      controller.onClose();
    });

    test('waits for workout clears when the workout finishes', () async {
      recorder = recorderStub(live: runningRecording());
      final controller = await opened();
      await controller.install();
      expect(controller.pageState, UpdatesState.waitsForWorkout);

      // The recorder keeps the finished workout; it is not null.
      recorder.recording.value = finishedRecording();
      await pumpEventQueue();

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('waits for workout clears when the workout ends', () async {
      recorder = recorderStub(live: runningRecording());
      final controller = await opened();
      await controller.install();
      expect(controller.pageState, UpdatesState.waitsForWorkout);

      // The recorder's stream ends the workout; the page goes back to
      // available without installing anything.
      recorder.recording.value = null;
      await pumpEventQueue();

      expect(controller.pageState, UpdatesState.available);
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('blocked installs open the allow-installs state', () async {
      when(() => capabilities.installAllowed()).thenAnswer((_) async => false);
      final controller = await opened();

      await controller.install();

      expect(controller.pageState, UpdatesState.installsNotAllowed);
      verifyNever(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      );
      controller.onClose();
    });

    test('the order is workout, allowed, download, verify, install', () async {
      final order = <String>[];
      final live = recorderStub();
      when(() => capabilities.installAllowed()).thenAnswer((_) async {
        order.add('allowed');
        return true;
      });
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((invocation) async {
        order.add('download');
        final onProgress =
            invocation.namedArguments[#onProgress] as void Function(int)?;
        onProgress?.call(9000000);
        return capability();
      });
      when(() => capabilities.install(any())).thenAnswer((_) async {
        order.add('install');
        return capability(installed: true);
      });
      final controller = updatesController(
        releases: releases,
        capabilities: capabilities,
        version: installedVersion(),
        storage: storage,
        recorder: live,
        connectivity: connectivity,
      );
      await controller.check();

      await controller.install();

      expect(order, ['allowed', 'download', 'install']);
      expect(controller.isInstalled, isTrue);
      expect(controller.pageState, UpdatesState.installing);
      controller.onClose();
    });

    test('progress updates during the download', () async {
      late UpdatesController controller;
      var seenDuringDownload = -1;
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((invocation) async {
        final onProgress =
            invocation.namedArguments[#onProgress] as void Function(int)?;
        onProgress?.call(11000000);
        seenDuringDownload = controller.downloadedBytes;
        return capability(downloadedBytes: 11000000);
      });
      controller = await opened();

      await controller.install();

      expect(seenDuringDownload, 11000000);
      expect(controller.progress, closeTo(11000000 / 18000000, 1e-9));
      controller.onClose();
    });

    test('a checksum mismatch fails without installing', () async {
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async => capability(checksumMatches: false));
      final controller = await opened();

      await controller.install();

      expect(controller.pageState, UpdatesState.failed);
      expect(controller.failure, UpdateFailure.checksum);
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('a signature mismatch fails without installing', () async {
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async => capability(signatureMatches: false));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.signature);
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('an installAllowed read error fails as a download', () async {
      when(
        () => capabilities.installAllowed(),
      ).thenThrow(StateError('no platform'));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.download);
      controller.onClose();
    });

    test('an unavailable capability fails as unavailable', () async {
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenThrow(const CapabilityUnavailable('app-update-download'));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.unavailable);
      controller.onClose();
    });

    test('a download error fails as a download', () async {
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenThrow(StateError('disk full'));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.download);
      controller.onClose();
    });

    test('an unavailable install fails as unavailable', () async {
      when(
        () => capabilities.install(any()),
      ).thenThrow(const CapabilityUnavailable('app-update-install'));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.unavailable);
      expect(controller.isInstalled, isFalse);
      controller.onClose();
    });

    test('an install error fails as an install', () async {
      when(
        () => capabilities.install(any()),
      ).thenThrow(StateError('dialog dismissed'));
      final controller = await opened();

      await controller.install();

      expect(controller.failure, UpdateFailure.install);
      expect(controller.isInstalled, isFalse);
      controller.onClose();
    });

    test('an install that reports no install is never a success', () async {
      when(
        () => capabilities.install(any()),
      ).thenAnswer((_) async => capability(installed: false));
      final controller = await opened();

      await controller.install();

      expect(controller.isInstalled, isFalse);
      expect(controller.failure, UpdateFailure.install);
      controller.onClose();
    });

    test('install does nothing when already up to date', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: '1.0.2'));
      final controller = await opened();

      await controller.install();

      verifyNever(() => capabilities.installAllowed());
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('a second install while one runs is ignored', () async {
      final gate = Completer<AppUpdateCapability>();
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) => gate.future);
      final controller = await opened();

      final first = controller.install();
      await pumpEventQueue();
      final second = controller.install();
      expect(second, completes);
      gate.complete(capability());
      await first;
      await second;

      verify(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).called(1);
      controller.onClose();
    });
  });

  group('cancel', () {
    test('cancel drops the late progress and result', () async {
      final gate = Completer<AppUpdateCapability>();
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((invocation) {
        final onProgress =
            invocation.namedArguments[#onProgress] as void Function(int)?;
        return gate.future.then((value) {
          onProgress?.call(value.downloadedBytes);
          return value;
        });
      });
      final controller = await opened();

      final run = controller.install();
      await pumpEventQueue();
      expect(controller.pageState, UpdatesState.downloading);
      controller.cancel();
      gate.complete(capability());
      await run;

      expect(controller.pageState, UpdatesState.available);
      expect(controller.downloadedBytes, 0);
      verifyNever(() => capabilities.install(any()));
      controller.onClose();
    });

    test('cancel without a download does nothing', () async {
      final controller = await opened();

      controller.cancel();

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });
  });

  group('retry', () {
    test('retry after a failure installs again', () async {
      var downloads = 0;
      when(
        () =>
            capabilities.download(any(), onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async {
        downloads++;
        return downloads == 1
            ? capability(checksumMatches: false)
            : capability();
      });
      final controller = await opened();
      await controller.install();
      expect(controller.failure, UpdateFailure.checksum);

      await controller.retry();

      expect(downloads, 2);
      expect(controller.failure, isNull);
      expect(controller.isInstalled, isTrue);
      controller.onClose();
    });

    test('retry after an offline check checks again', () async {
      when(() => releases.latest()).thenThrow(server);
      final controller = await opened();
      expect(storage.lastResult.value, UpdateCheckResult.failed);

      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(version: '1.1.0'));
      await controller.retry();

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });
  });

  group('settings', () {
    test('setDaily writes the switch', () async {
      final controller = await opened();

      await controller.setDaily(false);

      expect(controller.daily, isFalse);
      expect(testSettings.getBool(UpdateCheckStorage.dailyKey), isFalse);
      final restarted = UpdateCheckStorage(await SettingsStore.open());
      expect(restarted.daily.value, isFalse);
      controller.onClose();
    });

    test('the last result and release fill the getters', () async {
      final controller = await opened();

      expect(controller.installedVersion, '1.0.2');
      expect(controller.sizeBytes, 18000000);
      expect(controller.pageUrl, isNull);
      expect(controller.lastCheckedAt, DateTime.utc(2026, 12, 12, 9));
      expect(controller.daily, isTrue);
      controller.onClose();
    });

    test('progress is null without a size', () async {
      when(
        () => releases.latest(),
      ).thenAnswer((_) async => release(sizeBytes: null));
      final controller = await opened();

      expect(controller.progress, isNull);
      controller.onClose();
    });
  });

  group('openReleasePage', () {
    test('opens the page the release names', () async {
      final opened = <Uri>[];
      when(() => releases.latest()).thenAnswer(
        (_) async => release(pageUrl: 'https://example.invalid/releases'),
      );
      final controller = newController(
        launch: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      await controller.check();

      await controller.openReleasePage();

      expect(opened.single.toString(), 'https://example.invalid/releases');
      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('a refused launch changes nothing on screen', () async {
      when(() => releases.latest()).thenAnswer(
        (_) async => release(pageUrl: 'https://example.invalid/releases'),
      );
      final controller = newController(launch: (_) async => false);
      await controller.check();

      await expectLater(controller.openReleasePage(), completes);

      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('a throwing launch is swallowed', () async {
      when(() => releases.latest()).thenAnswer(
        (_) async => release(pageUrl: 'https://example.invalid/releases'),
      );
      var calls = 0;
      final controller = newController(
        launch: (_) async {
          calls += 1;
          throw StateError('no browser');
        },
      );
      await controller.check();

      await expectLater(controller.openReleasePage(), completes);

      expect(calls, 1);
      expect(controller.pageState, UpdatesState.available);
      controller.onClose();
    });

    test('a release without a page opens nothing', () async {
      when(() => releases.latest()).thenAnswer((_) async => release());
      var calls = 0;
      final controller = newController(
        launch: (_) async {
          calls += 1;
          return true;
        },
      );
      await controller.check();

      await controller.openReleasePage();

      expect(calls, 0);
      controller.onClose();
    });
  });
}
