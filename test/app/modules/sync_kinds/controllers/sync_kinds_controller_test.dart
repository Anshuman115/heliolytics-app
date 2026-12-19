import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/sync_kinds/controllers/sync_kinds_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../sync_kinds_test_support.dart';

void main() {
  tearDown(resetGetx);

  group('state', () {
    test('no run yet is idle', () {
      final controller = SyncKindsFixture().put();

      expect(controller.state, SyncKindsPageState.idle);
    });

    test('an open run is in progress with the kind being pulled', () {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(done: firstKinds(2), pulling: SyncKind.sleep),
        runState: const SyncRunSnapshot(
          phase: SyncPhase.fetching,
          progressPct: 61,
        ),
      );
      final controller = fixture.put();

      expect(controller.state, SyncKindsPageState.progress);
      expect(controller.kinds.current, SyncKind.sleep);
      expect(controller.kinds.doneCount, 2);
      expect(controller.progressPct, 61);
    });

    test('a stopped run with a failed kind is failed', () {
      final controller = SyncKindsFixture(
        kindsState: kindsWith(
          done: allKindsBut({SyncKind.breathingRate}),
          failed: [SyncKind.breathingRate],
        ),
      ).put();

      expect(controller.state, SyncKindsPageState.failed);
      expect(controller.kinds.doneCount, 15);
      expect(controller.kinds.failed.single.kind, SyncKind.breathingRate);
    });

    test('a stopped run with every kind done is done', () {
      final controller = SyncKindsFixture(
        kindsState: kindsWith(done: SyncKind.values),
      ).put();

      expect(controller.state, SyncKindsPageState.done);
    });

    test('an open run wins over the failed kinds it left', () {
      final controller = SyncKindsFixture(
        kindsState: kindsWith(failed: [SyncKind.stress]),
        runState: const SyncRunSnapshot(phase: SyncPhase.connecting),
      ).put();

      expect(controller.state, SyncKindsPageState.progress);
    });

    test('the same active run shows after leaving and returning', () {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(done: firstKinds(2), pulling: SyncKind.workouts),
        runState: const SyncRunSnapshot(
          phase: SyncPhase.fetching,
          progressPct: 14,
          kind: SyncKind.workouts,
          kindPosition: 3,
          kindTotal: 16,
          pages: 12,
          bytes: 1153433,
        ),
      );
      final first = SyncKindsController(sync: fixture.sync);
      expect(first.state, SyncKindsPageState.progress);
      expect(first.run.pages, 12);

      first.onClose();

      final again = SyncKindsController(sync: fixture.sync);
      addTearDown(again.onClose);
      expect(again.state, SyncKindsPageState.progress);
      expect(again.run.kind, SyncKind.workouts);
      expect(again.run.pages, 12);
      expect(again.run.bytes, 1153433);
      expect(again.kinds.position, 3);
    });

    test('the page follows the orchestrator as the run moves', () async {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(pulling: SyncKind.restingHr),
        runState: const SyncRunSnapshot(phase: SyncPhase.fetching),
      );
      final controller = fixture.put();
      var rebuilds = 0;
      controller.addListener(() => rebuilds++);

      fixture.kindsRx.value = kindsWith(
        done: [SyncKind.restingHr],
        pulling: SyncKind.sleep,
      );
      await Future<void>.delayed(Duration.zero);
      fixture.runRx.value = const SyncRunSnapshot();
      await Future<void>.delayed(Duration.zero);

      expect(rebuilds, 2);
      expect(controller.kinds.current, SyncKind.sleep);
      expect(controller.state, SyncKindsPageState.done);
    });
  });

  group('retry', () {
    test('runs one sync through the orchestrator', () async {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(failed: [SyncKind.stress]),
      );
      final controller = fixture.put();

      await controller.retry();

      expect(fixture.connects, 1);
      expect(controller.retrying.value, isFalse);
    });

    test('a second tap while one is open shares it', () async {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(failed: [SyncKind.stress]),
      )..connectGate = Completer<void>();
      final controller = fixture.put();

      final first = controller.retry();
      final second = controller.retry();
      await Future<void>.delayed(Duration.zero);

      expect(identical(first, second), isTrue);
      expect(fixture.connects, 1);
      expect(controller.retrying.value, isTrue);

      fixture.connectGate!.complete();
      await first;

      expect(controller.retrying.value, isFalse);
    });

    test('after one ends a new tap starts a new sync', () async {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(failed: [SyncKind.stress]),
      );
      final controller = fixture.put();

      await controller.retry();
      await controller.retry();

      expect(fixture.connects, 2);
    });

    test('a sync that throws is logged and frees the button', () async {
      final fixture = SyncKindsFixture(
        kindsState: kindsWith(failed: [SyncKind.stress]),
      );
      when(() => fixture.sync.manualSync()).thenThrow(StateError('boom'));
      final controller = fixture.put();

      await controller.retry();

      expect(controller.retrying.value, isFalse);
    });
  });
}
