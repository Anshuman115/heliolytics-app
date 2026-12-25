import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';

import '../updates_test_support.dart';

void main() {
  late FakeReleases releases;
  late FakeUpdates updates;
  late MockWorkoutRecorder recorder;
  late List<Uri> launched;

  setUp(() {
    releases = FakeReleases(
      release: release(),
      checkedAt: DateTime.utc(2026, 12, 12),
    );
    updates = FakeUpdates();
    recorder = recorderStub();
    launched = [];
  });

  UpdatesController opened() {
    final controller = UpdatesController(
      releases: releases,
      updates: updates,
      recorder: recorder,
      connection: () async => [ConnectivityResult.wifi],
      launch: (uri) async {
        launched.add(uri);
        return true;
      },
    )..onInit();
    addTearDown(controller.onClose);
    return controller;
  }

  test('opening the page asks nothing', () {
    expect(opened().pageState, UpdatesState.available);
    expect(releases.checks, 0);
  });

  test('an equal or older release is up to date', () {
    releases.latest.value = release(version: '1.0.2');

    expect(opened().pageState, UpdatesState.upToDate);
  });

  test('before the first answer it claims nothing', () {
    releases = FakeReleases();

    expect(opened().pageState, UpdatesState.unchecked);
  });

  for (final (failure, state) in [
    (ReleaseCheckFailure.offline, UpdatesState.offline),
    (ReleaseCheckFailure.rateLimited, UpdatesState.checkFailed),
    (ReleaseCheckFailure.unreadable, UpdatesState.checkFailed),
  ]) {
    test('Check now says ${failure.name}', () async {
      releases.answer = () async => failure;
      final controller = opened();

      await controller.check();

      expect(controller.pageState, state);
      expect(controller.checkFailure, failure);
    });
  }

  test('checking shows until the answer, and only one runs', () async {
    final reply = Completer<ReleaseCheckFailure?>();
    releases.answer = () => reply.future;
    final controller = opened();

    final run = controller.check();
    unawaited(controller.check());

    expect(controller.pageState, UpdatesState.checking);
    reply.complete(null);
    await run;
    expect(releases.checks, 1);
    expect(controller.pageState, UpdatesState.available);
  });

  test('a release with no APK for the phone downloads nothing', () async {
    releases.latest.value = release(apk: false);

    await opened().install();

    expect(updates.installs, 0);
  });

  test('a running workout waits, and ending it frees the install', () async {
    recorder = recorderStub(live: runningRecording());
    final controller = opened();

    await controller.install();
    expect(controller.pageState, UpdatesState.waitsForWorkout);
    expect(updates.installs, 0);

    recorder.recording.value = null;
    await pumpEventQueue();
    expect(controller.pageState, UpdatesState.available);
  });

  test('a refused install permission downloads nothing', () async {
    updates
      ..allowed = false
      ..allowsWhenAsked = false;
    final controller = opened();

    await controller.install();
    await controller.allowInstalls();

    expect(controller.pageState, UpdatesState.installsNotAllowed);
    expect(updates.installs, 0);
  });

  test('download progress, then installing', () async {
    final controller = opened();
    await controller.install();

    updates.stream!.add(
      const UpdateEvent(UpdateStep.downloading, progress: 0.5),
    );
    await pumpEventQueue();
    expect(controller.pageState, UpdatesState.downloading);
    expect(controller.downloadedBytes, 9000000);

    updates.stream!.add(const UpdateEvent(UpdateStep.installing));
    await pumpEventQueue();
    expect(controller.pageState, UpdatesState.installing);
  });

  for (final failure in UpdateFailure.values) {
    test('${failure.name} is shown and Retry downloads again', () async {
      updates.events = [UpdateEvent(UpdateStep.failed, failure: failure)];
      final controller = opened();

      await controller.install();
      await pumpEventQueue();
      expect(controller.pageState, UpdatesState.failed);
      expect(controller.failure, failure);

      updates.events = const [];
      await controller.retry();
      expect(updates.installs, 2);
      expect(controller.pageState, UpdatesState.downloading);
    });
  }

  test("Cancel on Android's dialog returns to Install", () async {
    updates.events = const [
      UpdateEvent(UpdateStep.installing),
      UpdateEvent(UpdateStep.cancelled),
    ];
    final controller = opened();

    await controller.install();
    await pumpEventQueue();

    expect(controller.pageState, UpdatesState.available);
    expect(controller.failure, isNull);
  });

  test('a throwing installer is an install failure', () async {
    final controller = opened();
    await controller.install();

    updates.stream!.addError(StateError('no plugin'));
    await pumpEventQueue();

    expect(controller.failure, UpdateFailure.install);
  });

  test('Cancel drops the download and late events', () async {
    final controller = opened();
    await controller.install();

    controller.cancel();
    updates.stream!.add(const UpdateEvent(UpdateStep.installing));
    await pumpEventQueue();

    expect(controller.pageState, UpdatesState.available);
    expect(updates.cancels, 1);
  });

  test('leaving the page stops a download', () async {
    final controller = opened();
    await controller.install();

    controller.onClose();

    expect(updates.cancels, 1);
  });

  test('a second tap during a download is ignored', () async {
    final controller = opened();

    await Future.wait([controller.install(), controller.install()]);
    await controller.install();

    expect(updates.installs, 1);
  });

  test('an install with no answer can start again', () async {
    updates.events = const [UpdateEvent(UpdateStep.installing)];
    final controller = opened();
    await controller.install();
    await pumpEventQueue();

    await controller.install();

    expect(updates.installs, 2);
  });

  test('the release page opens, or the releases list without one', () async {
    final controller = opened();

    await controller.openReleasePage();
    releases.latest.value = null;
    await controller.openReleasePage();

    expect(launched, [
      Uri.parse('https://example.invalid/releases'),
      Uri.parse(ReleaseService.releasesPage),
    ]);
  });
}
