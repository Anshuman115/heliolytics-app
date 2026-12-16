import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';

import 'updates_test_support.dart';
import '../../../support/memory_settings.dart';

/// 09:00 UTC on 12 December 2026, the clock every frame is drawn on.
final DateTime updatesViewNow = DateTime.utc(2026, 12, 12, 9);

/// The APK size every frame draws: 18 MB.
const int updatesViewSize = 18000000;

/// The release page every frame names, so the rows and button draw.
const String updatesViewPageUrl = 'https://example.invalid/releases';

/// The three notes state 01 and 07 list.
const List<String> updatesViewNotes = [
  'Sleep plan nudges',
  'Faster strap sync',
  'Fixes and polish',
];

/// The OpenPencil stems, in export order.
const List<String> updatesViewStems = [
  '00-up-to-date',
  '01-available-release-notes',
  '02-downloading',
  '03-installing',
  '04-failed-retry',
  '05-checking',
  '06-offline',
  '07-waits-for-workout',
  '08-installs-not-allowed',
];

/// One OpenPencil state over mock services, with the controller already driven into
/// that state.
class UpdatesViewFixture {
  UpdatesViewFixture._({
    required this.controller,
    required bool install,
    required bool checkAgain,
  }) : _install = install,
       _checkAgain = checkAgain;

  final UpdatesController controller;
  final bool _install;
  final bool _checkAgain;

  /// Puts the controller, which runs its first check; after that settles,
  /// the install starts on the next frame for the download states.
  UpdatesController put() {
    Get.put<UpdatesController>(controller);
    if (_install || _checkAgain) {
      unawaited(
        Future<void>.delayed(Duration.zero).then((_) {
          if (_install) return controller.install();
          return controller.check();
        }),
      );
    }
    return controller;
  }

  static UpdatesViewFixture build(String stem) {
    final releases = MockReleaseService();
    final capabilities = MockUpdateCapabilities();
    final recorder = recorderStub(
      live: stem == '07-waits-for-workout' ? runningRecording() : null,
    );
    final connectivity = ConnectivityState();
    var install = false;
    var checkAgain = false;

    when(() => capabilities.installAllowed()).thenAnswer((_) async => true);
    when(
      () => capabilities.install(any()),
    ).thenAnswer((_) async => capability(installed: true));
    when(
      () => capabilities.download(any(), onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) async => capability());

    void latestIs(AppRelease value) {
      when(() => releases.latest()).thenAnswer((_) async => value);
    }

    switch (stem) {
      case '00-up-to-date':
        latestIs(
          release(
            version: '1.0.2',
            notes: const [],
            pageUrl: updatesViewPageUrl,
          ),
        );
      case '01-available-release-notes':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
      case '02-downloading':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
        when(
          () => capabilities.download(
            any(),
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((invocation) async {
          final onProgress =
              invocation.namedArguments[#onProgress] as void Function(int)?;
          onProgress?.call(11200000);
          return Completer<AppUpdateCapability>().future;
        });
        install = true;
      case '03-installing':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
        when(
          () => capabilities.download(
            any(),
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((invocation) async {
          final onProgress =
              invocation.namedArguments[#onProgress] as void Function(int)?;
          onProgress?.call(updatesViewSize);
          return capability();
        });
        when(
          () => capabilities.install(any()),
        ).thenAnswer((_) => Completer<AppUpdateCapability>().future);
        install = true;
      case '04-failed-retry':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
        when(
          () => capabilities.download(
            any(),
            onProgress: any(named: 'onProgress'),
          ),
        ).thenAnswer((invocation) async {
          final onProgress =
              invocation.namedArguments[#onProgress] as void Function(int)?;
          onProgress?.call(7000000);
          return capability(downloadedBytes: 7000000, checksumMatches: false);
        });
        install = true;
      case '05-checking':
        when(
          () => releases.latest(),
        ).thenAnswer((_) => Completer<AppRelease>().future);
      case '06-offline':
        var checks = 0;
        when(() => releases.latest()).thenAnswer((_) async {
          checks += 1;
          if (checks == 1) {
            return release(
              version: '1.0.2',
              notes: const [],
              pageUrl: updatesViewPageUrl,
            );
          }
          connectivity.offline.value = true;
          throw DioException(
            requestOptions: RequestOptions(path: '/api/releases/latest'),
            type: DioExceptionType.connectionError,
          );
        });
        checkAgain = true;
      case '07-waits-for-workout':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
        install = true;
      case '08-installs-not-allowed':
        latestIs(
          release(
            version: '1.1.0',
            notes: updatesViewNotes,
            pageUrl: updatesViewPageUrl,
          ),
        );
        when(
          () => capabilities.installAllowed(),
        ).thenAnswer((_) async => false);
        install = true;
    }

    final controller = updatesController(
      releases: releases,
      capabilities: capabilities,
      version: installedVersion(),
      storage: UpdateCheckStorage(testSettings),
      recorder: recorder,
      connectivity: connectivity,
      now: () => updatesViewNow,
    );
    return UpdatesViewFixture._(
      controller: controller,
      install: install,
      checkAgain: checkAgain,
    );
  }
}
