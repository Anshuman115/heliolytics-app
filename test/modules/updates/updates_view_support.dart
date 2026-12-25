import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';

import 'updates_test_support.dart';

/// 09:00 UTC on 12 December 2026, the clock every frame is drawn on.
final DateTime updatesViewNow = DateTime.utc(2026, 12, 12, 9);

const List<String> updatesViewNotes = [
  'Sleep plan nudges',
  'Faster strap sync',
  'Fixes and polish',
];

/// The page states, the first nine in the OpenPencil export order.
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
  '09-check-failed',
  '10-unchecked',
  '11-no-apk',
  '12-signature-conflict',
];

/// One page state over fake services.
class UpdatesViewFixture {
  UpdatesViewFixture._(this.controller, this.updates, this._drive);

  final UpdatesController controller;
  final FakeUpdates updates;
  final Future<void> Function()? _drive;

  /// Registers the controller; the state is reached on the next frame.
  UpdatesController put() {
    Get.put<UpdatesController>(controller);
    final drive = _drive;
    if (drive != null) {
      unawaited(Future<void>.delayed(Duration.zero).then((_) => drive()));
    }
    return controller;
  }

  static UpdatesViewFixture build(String stem) {
    final newer = release(notes: updatesViewNotes, apk: stem != '11-no-apk');
    final releases = FakeReleases(
      release: stem == '00-up-to-date' || stem == '10-unchecked' ? null : newer,
      checkedAt: stem == '10-unchecked' ? null : updatesViewNow,
    );
    final updates = FakeUpdates();
    final controller = UpdatesController(
      releases: releases,
      updates: updates,
      recorder: recorderStub(
        live: stem == '07-waits-for-workout' ? runningRecording() : null,
      ),
      now: () => updatesViewNow,
      connection: () async => [ConnectivityResult.mobile],
    );

    Future<void> failCheck(ReleaseCheckFailure failure) {
      releases.answer = () async => failure;
      return controller.check();
    }

    Future<void> Function()? drive = controller.install;
    switch (stem) {
      case '02-downloading':
        updates.events = const [
          UpdateEvent(UpdateStep.downloading, progress: 0.62),
        ];
      case '03-installing':
        updates.events = const [UpdateEvent(UpdateStep.installing)];
      case '04-failed-retry':
        updates.events = const [
          UpdateEvent(UpdateStep.downloading, progress: 0.39),
          UpdateEvent(UpdateStep.failed, failure: UpdateFailure.checksum),
        ];
      case '12-signature-conflict':
        updates.events = const [
          UpdateEvent(UpdateStep.failed, failure: UpdateFailure.signature),
        ];
      case '07-waits-for-workout':
        break;
      case '08-installs-not-allowed':
        updates.allowed = false;
      case '05-checking':
        releases.answer = () => Completer<ReleaseCheckFailure?>().future;
        drive = controller.check;
      case '06-offline':
        drive = () => failCheck(ReleaseCheckFailure.offline);
      case '09-check-failed':
        drive = () => failCheck(ReleaseCheckFailure.rateLimited);
      default:
        drive = null;
    }
    return UpdatesViewFixture._(controller, updates, drive);
  }
}
