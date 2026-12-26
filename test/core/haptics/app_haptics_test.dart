import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

import '../../support/haptics_support.dart';

SyncFailed _failed([SyncFailureCause cause = SyncFailureCause.other]) =>
    SyncFailed('Stopped', cause: cause);

void main() {
  // First, while no Flutter binding exists yet.
  test('without a Flutter binding nothing plays and nothing throws', () {
    expect(AppHaptics.inForeground, isFalse);
    AppHaptics.action();
  });

  group('AppHaptics', () {
    test('each call plays its own type once', () async {
      final felt = recordHaptics();

      AppHaptics.selection();
      AppHaptics.light();
      AppHaptics.action();
      AppHaptics.success();
      AppHaptics.failure();
      await pumpEventQueue();

      expect(felt, [
        selectionTick,
        lightTick,
        actionTick,
        successTick,
        failureTick,
      ]);
    });

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.detached,
    ]) {
      test('nothing plays while the app is ${state.name}', () async {
        final felt = recordHaptics();
        moveAppTo(state);

        AppHaptics.action();
        AppHaptics.failure();
        await pumpEventQueue();
        expect(felt, isEmpty);

        moveAppTo(AppLifecycleState.resumed);
        await pumpEventQueue();
        expect(felt, isEmpty, reason: 'coming back replays nothing');
      });
    }

    test('a phone that refuses never reaches the caller', () async {
      final felt = recordHaptics(fails: true);
      final escaped = <Object>[];

      await runZonedGuarded(() async {
        AppHaptics.success();
        await pumpEventQueue();
      }, (error, _) => escaped.add(error));

      expect(felt, [successTick]);
      expect(escaped, isEmpty);
    });
  });

  group('a sync the user asked for', () {
    test('a failure is felt once and handed on unchanged', () async {
      final felt = recordHaptics();
      final failed = _failed();

      final outcome = await withManualSyncFeedback(Future.value(failed));

      expect(outcome, same(failed));
      expect(felt, [failureTick]);
    });

    test('a thrown error is felt once and thrown on unchanged', () async {
      final felt = recordHaptics();
      final error = StateError('strap gone');

      await expectLater(
        withManualSyncFeedback(Future.error(error)),
        throwsA(same(error)),
      );

      expect(felt, [failureTick]);
    });

    test('an unhandled error is not swallowed', () async {
      recordHaptics();
      final escaped = <Object>[];
      final error = StateError('strap gone');

      await runZonedGuarded(() async {
        unawaited(withManualSyncFeedback(Future.error(error)));
        await pumpEventQueue();
      }, (error, _) => escaped.add(error));

      expect(escaped, [same(error)]);
    });

    test('a phone that refuses does not change the result', () async {
      recordHaptics(fails: true);
      final failed = _failed();

      expect(await withManualSyncFeedback(Future.value(failed)), same(failed));
      await pumpEventQueue();
    });

    for (final (name, outcome) in <(String, SyncRunOutcome)>[
      ('an accepted upload', const SyncAccepted()),
      ('a partial upload', const SyncAccepted(partial: true)),
      ('nothing new', const SyncNothingNew()),
      ('an upload held by choice', const SyncFailed('Waits', held: true)),
      (
        'an upload the server is still saving',
        const SyncFailed('Waits', serverNeedsTime: true),
      ),
      ('a cancelled run', _failed(SyncFailureCause.cancelled)),
      ('the Bluetooth prompt', _failed(SyncFailureCause.bluetoothOff)),
      ('the permission prompt', _failed(SyncFailureCause.permissionMissing)),
    ]) {
      test('$name is silent', () async {
        final felt = recordHaptics();

        expect(
          await withManualSyncFeedback(Future.value(outcome)),
          same(outcome),
        );

        expect(felt, isEmpty);
      });
    }

    test('two callers on one future feel one failure', () async {
      final felt = recordHaptics();
      final run = Completer<SyncRunOutcome>();
      final failed = _failed();

      final callers = [
        withManualSyncFeedback(run.future),
        withManualSyncFeedback(run.future),
      ];
      run.complete(failed);

      expect(await Future.wait(callers), everyElement(same(failed)));
      expect(felt, [failureTick]);
    });

    test('two callers on one future feel one thrown error', () async {
      final felt = recordHaptics();
      final run = Completer<SyncRunOutcome>();

      final callers = [
        for (var i = 0; i < 2; i++)
          expectLater(withManualSyncFeedback(run.future), throwsStateError),
      ];
      run.completeError(StateError('strap gone'));

      await Future.wait(callers);
      expect(felt, [failureTick]);
    });

    test('a caller that wraps the run it joins adds no failure', () async {
      final felt = recordHaptics();
      final run = Completer<SyncRunOutcome>();
      Future<SyncRunOutcome> turnOnAndJoin() async => run.future;

      final callers = [
        withManualSyncFeedback(turnOnAndJoin()),
        withManualSyncFeedback(run.future),
      ];
      run.complete(_failed());

      await Future.wait(callers);
      expect(felt, [failureTick]);
    });

    test('the same failure of a later run is felt again', () async {
      final felt = recordHaptics();
      const failed = SyncFailed('Stopped');

      await withManualSyncFeedback(Future.value(failed));
      await withManualSyncFeedback(Future.value(failed));

      expect(felt, [failureTick, failureTick]);
    });

    test('a failure that ends in the background is silent', () async {
      final felt = recordHaptics();
      final run = Completer<SyncRunOutcome>();
      final watched = withManualSyncFeedback(run.future);

      moveAppTo(AppLifecycleState.paused);
      run.complete(_failed());
      await watched;
      moveAppTo(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(felt, isEmpty);
    });
  });
}
