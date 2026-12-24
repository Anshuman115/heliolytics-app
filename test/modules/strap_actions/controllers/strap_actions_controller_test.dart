import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_actions/controllers/strap_actions_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../strap_actions_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
  });

  // The link frames stay built for WP-24, so these tests show them.
  setUp(() => StrapActionsController.backgroundLinkShown = true);
  tearDown(() {
    StrapActionsController.backgroundLinkShown = false;
    resetGetx();
  });

  group('state', () {
    test(
      'manage when the strap is linked and the background link is on',
      () async {
        final fixture = StrapActionsFixture();
        final controller = await fixture.putAndLoad();

        expect(controller.state, StrapActionsPageState.manage);
        expect(controller.strapLabel.value, 'HELIO ..A3F2');
        expect(controller.batteryPercent, 84);
      },
    );

    test('backgroundConnection when the background link is off', () async {
      final fixture = StrapActionsFixture(
        backgroundState: backgroundValues(linked: false),
      );
      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapActionsPageState.backgroundConnection);
    });

    test('backgroundUnsupported when the phone cannot keep the link', () async {
      final fixture = StrapActionsFixture(
        backgroundState: backgroundValues(supported: false, linked: false),
      );
      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapActionsPageState.backgroundUnsupported);
    });

    test('the background frames stay off while the link is hidden', () async {
      StrapActionsController.backgroundLinkShown = false;
      for (final backgroundState in [
        backgroundValues(linked: false),
        backgroundValues(supported: false, linked: false),
      ]) {
        final fixture = StrapActionsFixture(backgroundState: backgroundState);
        final controller = await fixture.putAndLoad();

        expect(controller.state, StrapActionsPageState.manage);
        Get.reset();
      }
    });

    test('strapNotConnected when the link is down', () async {
      final fixture = StrapActionsFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapActionsPageState.strapNotConnected);
    });

    test('reconnecting while the link attempt retries', () async {
      final fixture = StrapActionsFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        ),
        phase: BandConnectPhase.retrying,
      );
      final controller = await fixture.putAndLoad();

      expect(controller.retrying, isTrue);
      expect(controller.state, StrapActionsPageState.reconnecting);
    });

    test('restarting while a restart runs, then manage again', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();
      final gate = Completer<StrapRestartOutcome>();
      when(() => fixture.restart.restart()).thenAnswer((_) => gate.future);

      final call = controller.restart();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state, StrapActionsPageState.restarting);

      fixture.bandRx.value = unlinked;
      gate.complete(StrapRestartOutcome.accepted);
      await call;
      expect(controller.state, StrapActionsPageState.manage);
    });

    test('restartFailed after a failed restart', () async {
      final fixture = StrapActionsFixture(restartFails: true);
      final controller = await fixture.putAndLoad();

      await controller.restart();

      expect(controller.state, StrapActionsPageState.restartFailed);
      expect(controller.notice.value, StrapActionsNotice.restartFailed);
    });

    test('a dialog opens by a call, not by data', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();

      controller.openForgetConfirm();
      expect(controller.dialog.value, StrapActionsPageState.forgetConfirm);

      controller.closeDialog();
      expect(controller.dialog.value, isNull);
    });
  });

  group('load', () {
    test('a hidden background link never reads the sample', () async {
      StrapActionsController.backgroundLinkShown = false;
      final fixture = StrapActionsFixture(
        backgroundFails: true,
        initialLastSyncAt: actionsNow,
      );
      final controller = await fixture.putAndLoad();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.strapLabel.value, 'HELIO ..A3F2');
      verifyNever(() => fixture.background.fetch());
    });

    test(
      'keeps the last values and reports failed when a read throws',
      () async {
        final fixture = StrapActionsFixture(initialLastSyncAt: actionsNow);
        final controller = await fixture.putAndLoad();
        expect(controller.sinceLastSync, Duration.zero);

        fixture.backgroundFails = true;
        await controller.load();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.strapLabel.value, 'HELIO ..A3F2');
      },
    );

    test('a reply from an older load never replaces a newer one', () async {
      final gate = Completer<void>();
      var reads = 0;
      final fixture = StrapActionsFixture();
      final controller = fixture.put();
      when(() => fixture.band.savedStrapName()).thenAnswer((_) async {
        reads++;
        if (reads == 1) {
          await gate.future;
          return 'OLD';
        }
        return 'NEW';
      });

      final first = controller.load();
      final second = controller.load();
      await second;
      gate.complete();
      await first;

      expect(controller.strapLabel.value, 'NEW ..A3F2');
    });
  });

  group('restart support', () {
    test('a link that reports several changes is asked once', () async {
      final fixture = StrapActionsFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();
      final gate = Completer<bool>();
      when(() => fixture.restart.reportsKey()).thenAnswer((_) => gate.future);

      fixture.bandRx.value = linked;
      await pumpEventQueue();
      for (final op in [BandSessionOp.strapConfig, BandSessionOp.sync]) {
        fixture.bandRx.value = linked.copyWith(activeOp: op);
        await pumpEventQueue();
      }
      gate.complete(true);
      await pumpEventQueue();

      verify(() => fixture.restart.reportsKey()).called(1);
      expect(controller.probeFailed.value, isFalse);
      expect(controller.restartSupported.value, isTrue);
    });

    test(
      'load asks a connected strap for key 0x2D and never restarts',
      () async {
        final fixture = StrapActionsFixture();
        final controller = await fixture.putAndLoad();

        verify(() => fixture.restart.reportsKey()).called(1);
        verifyNever(() => fixture.restart.restart());
        expect(controller.restartSupported.value, isTrue);
      },
    );

    test('a strap without the key turns support off', () async {
      final fixture = StrapActionsFixture()..restartReportsKey = false;
      final controller = await fixture.putAndLoad();

      expect(controller.restartSupported.value, isFalse);
    });

    test('a failed read leaves support unknown, not the page', () async {
      final fixture = StrapActionsFixture();
      when(() => fixture.restart.reportsKey()).thenThrow(StateError('read'));
      final controller = await fixture.putAndLoad();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.restartSupported.value, isNull);
      expect(controller.state, StrapActionsPageState.manage);
    });

    test('a strap that is not connected is not asked', () async {
      final fixture = StrapActionsFixture(bandState: unlinked);
      await fixture.putAndLoad();

      verifyNever(() => fixture.restart.reportsKey());
    });
  });

  group('battery settings', () {
    test('opens the phone settings once for two taps', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();
      final gate = Completer<void>();
      when(
        () => fixture.phone.openBatteryOptimisation(),
      ).thenAnswer((_) => gate.future);

      final first = controller.openBatterySettings();
      final second = controller.openBatterySettings();
      gate.complete();
      await Future.wait([first, second]);

      verify(() => fixture.phone.openBatteryOptimisation()).called(1);
    });

    test('a failure keeps the page', () async {
      final fixture = StrapActionsFixture(batterySettingsFail: true);
      final controller = await fixture.putAndLoad();

      await controller.openBatterySettings();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.notice.value, isNull);
    });
  });

  group('restart', () {
    test(
      'writes once, then waits for a new session and ends Connected',
      () async {
        final fixture = StrapActionsFixture();
        final controller = await fixture.putAndLoad();

        await controller.restart();

        verify(() => fixture.restart.restart()).called(1);
        verify(() => fixture.band.open(BandSessionOp.sync)).called(1);
        expect(controller.restartReconnecting.value, isFalse);
        expect(controller.restartFailed.value, isFalse);
        expect(controller.state, StrapActionsPageState.manage);
      },
    );

    test(
      'a drop before the answer shows Reconnecting until a new session',
      () async {
        final fixture = StrapActionsFixture(
          restartOutcome: StrapRestartOutcome.disconnected,
        );
        final controller = await fixture.putAndLoad();
        final states = <StrapActionsPageState>[];
        var opens = 0;
        when(() => fixture.band.open(any())).thenAnswer((_) async {
          opens++;
          states.add(controller.state);
          fixture.bandRx.value = linked;
          return fixture.lease;
        });

        await controller.restart();

        expect(states, [StrapActionsPageState.reconnecting]);
        expect(opens, 1);
        expect(controller.state, StrapActionsPageState.manage);
        verify(() => fixture.restart.restart()).called(1);
      },
    );

    test(
      'a strap that never returns ends with a connect failure, not a resend',
      () async {
        final fixture = StrapActionsFixture(openFails: true);
        final controller = await fixture.putAndLoad();

        await controller.restart();

        verify(() => fixture.restart.restart()).called(1);
        expect(controller.restartReconnecting.value, isFalse);
        expect(controller.notice.value, StrapActionsNotice.connectFailed);
      },
    );

    test('Cancel stops the reconnect after a restart', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();
      var opens = 0;
      when(() => fixture.band.open(any())).thenAnswer((_) async {
        opens++;
        await controller.disconnect();
        throw StateError('open');
      });

      await controller.restart();

      expect(opens, 1);
      expect(controller.restartReconnecting.value, isFalse);
      expect(controller.connectFailed.value, isFalse);
    });

    test(
      'a lost answer says the outcome is unknown and never resends',
      () async {
        final fixture = StrapActionsFixture(
          restartOutcome: StrapRestartOutcome.noReply,
        );
        final controller = await fixture.putAndLoad();

        await controller.restart();

        expect(controller.state, StrapActionsPageState.restartFailed);
        expect(controller.restartOutcomeUnknown.value, isTrue);
        expect(
          controller.notice.value,
          StrapActionsNotice.restartOutcomeUnknown,
        );
        verify(() => fixture.restart.restart()).called(1);
        verifyNever(() => fixture.band.open(any()));
      },
    );

    test(
      'refresh clears the unknown outcome and reads the strap again',
      () async {
        final fixture = StrapActionsFixture(
          restartOutcome: StrapRestartOutcome.noReply,
        );
        final controller = await fixture.putAndLoad();
        await controller.restart();

        await controller.refreshAfterRestart();

        expect(controller.restartOutcomeUnknown.value, isFalse);
        expect(controller.restartFailed.value, isFalse);
        expect(controller.notice.value, isNull);
        verify(() => fixture.restart.reportsKey()).called(greaterThan(1));
      },
    );

    test('a strap without the key is not restarted', () async {
      final fixture = StrapActionsFixture(
        restartOutcome: StrapRestartOutcome.unsupported,
      );
      final controller = await fixture.putAndLoad();

      await controller.restart();

      expect(controller.restartSupported.value, isFalse);
      expect(controller.state, StrapActionsPageState.restartFailed);
      verifyNever(() => fixture.band.open(any()));
    });

    test('a restart tapped while not connected sends nothing', () async {
      final fixture = StrapActionsFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();

      await controller.restart();

      verifyNever(() => fixture.restart.restart());
      expect(controller.notice.value, StrapActionsNotice.restartFailed);
    });

    test('a failed restart sets the notice and a retry clears it', () async {
      final fixture = StrapActionsFixture(restartFails: true);
      final controller = await fixture.putAndLoad();
      await controller.restart();
      expect(controller.restartFailed.value, isTrue);
      expect(controller.notice.value, StrapActionsNotice.restartFailed);

      fixture.restartFails = false;
      await controller.restart();

      expect(controller.restartFailed.value, isFalse);
      expect(controller.notice.value, isNull);
      expect(controller.state, StrapActionsPageState.manage);
    });

    test('a second tap joins the open restart', () async {
      final gate = Completer<StrapRestartOutcome>();
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();
      when(() => fixture.restart.restart()).thenAnswer((_) => gate.future);

      final first = controller.restart();
      final second = controller.restart();
      expect(identical(first, second), isTrue);

      fixture.bandRx.value = unlinked;
      gate.complete(StrapRestartOutcome.accepted);
      await first;
      verify(() => fixture.restart.restart()).called(1);
    });
  });

  group('writes', () {
    test(
      'disconnect drops the link and a second tap joins the open call',
      () async {
        final gate = Completer<void>();
        final fixture = StrapActionsFixture();
        final controller = await fixture.putAndLoad();
        when(() => fixture.band.disconnect()).thenAnswer((_) async {
          await gate.future;
        });

        final first = controller.disconnect();
        final second = controller.disconnect();
        expect(identical(first, second), isTrue);

        gate.complete();
        await first;
        verify(() => fixture.band.disconnect()).called(1);
      },
    );

    test(
      'a failed disconnect is kept as a notice and the retry is the same call',
      () async {
        final fixture = StrapActionsFixture(disconnectFails: true);
        final controller = await fixture.putAndLoad();

        await controller.disconnect();
        expect(controller.disconnectFailed.value, isTrue);
        expect(controller.notice.value, StrapActionsNotice.disconnectFailed);

        fixture.disconnectFails = false;
        await controller.disconnect();
        expect(controller.disconnectFailed.value, isFalse);
        expect(controller.notice.value, isNull);
      },
    );

    test('forget clears the saved details on success', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();

      await controller.forget();

      expect(controller.strapLabel.value, '..');
      expect(controller.battery.value, isNull);
      verify(() => fixture.setup.forgetStrap()).called(1);
    });

    test('a failed forget keeps the saved details', () async {
      final fixture = StrapActionsFixture(forgetFails: true);
      final controller = await fixture.putAndLoad();

      await controller.forget();

      expect(controller.forgetFailed.value, isTrue);
      expect(controller.notice.value, StrapActionsNotice.forgetFailed);
      expect(controller.strapLabel.value, 'HELIO ..A3F2');
    });

    test(
      'the background toggle saves the new value and joins a second tap',
      () async {
        final gate = Completer<void>();
        final fixture = StrapActionsFixture();
        final controller = await fixture.putAndLoad();
        when(() => fixture.background.setLinked(any())).thenAnswer((_) async {
          await gate.future;
          return backgroundValues(linked: false);
        });

        final first = controller.setBackgroundLinked(false);
        final second = controller.setBackgroundLinked(true);
        expect(identical(first, second), isTrue);

        gate.complete();
        await first;
        expect(controller.backgroundLinked, isFalse);
        verify(() => fixture.background.setLinked(false)).called(1);
      },
    );

    test('a failed link toggle keeps the old value', () async {
      final fixture = StrapActionsFixture();
      final controller = await fixture.putAndLoad();
      when(
        () => fixture.background.setLinked(any()),
      ).thenThrow(StateError('write'));

      await controller.setBackgroundLinked(false);

      expect(controller.backgroundLinked, isTrue);
      expect(controller.notice.value, StrapActionsNotice.linkFailed);
    });

    test(
      'connect opens one attempt and a failure sets connectFailed',
      () async {
        final fixture = StrapActionsFixture(openFails: true);
        final controller = await fixture.putAndLoad();

        await controller.connect();

        expect(controller.connectFailed.value, isTrue);
        expect(controller.notice.value, StrapActionsNotice.connectFailed);

        fixture.openFails = false;
        await controller.connect();
        expect(controller.connectFailed.value, isFalse);
        expect(controller.notice.value, isNull);
        verify(() => fixture.band.connectStrap()).called(2);
      },
    );
  });
}
