import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/band_alerts/controllers/band_alerts_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../band_alerts_test_support.dart';

void main() {
  tearDown(resetGetx);

  group('pageState', () {
    test('bootstrapping while the service reads its saved state', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(isLoading: true),
      ).put();

      expect(controller.pageState, BandAlertsPageState.bootstrapping);
    });

    test('forward off with no app is nothing to forward', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(forwardCalls: false)),
      ).put();

      expect(controller.pageState, BandAlertsPageState.forwardOffNoApps);
    });

    test('off with two or more gates closed asks for setup', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(callsOnly: true),
          readiness: noGates,
        ),
      ).put();

      expect(controller.missingGates, 2);
      expect(controller.pageState, BandAlertsPageState.offSetupRequired);
    });

    test('off with one gate closed is blocked', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(callsOnly: true),
          readiness: oneGateMissing,
        ),
      ).put();

      expect(controller.missingGates, 1);
      expect(controller.pageState, BandAlertsPageState.enableBlocked);
    });

    test('off with every gate open is ready', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(callsOnly: true)),
      ).put();

      expect(controller.pageState, BandAlertsPageState.offReady);
    });

    test('on with calls only is calls only', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(enabled: true, callsOnly: true),
          runtime: BandAlertsRuntime.forwarding,
        ),
      ).put();

      expect(controller.pageState, BandAlertsPageState.callsOnly);
    });

    test('on with a blocked gate is blocked even while forwarding waits', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          readiness: oneGateMissing,
          runtime: BandAlertsRuntime.actionNeeded,
        ),
      ).put();

      expect(controller.pageState, BandAlertsPageState.enableBlocked);
    });

    test('on and forwarding is connected', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          runtime: BandAlertsRuntime.forwarding,
        ),
      ).put();

      expect(controller.pageState, BandAlertsPageState.onConnected);
    });

    test('on with the link opening is connecting', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          runtime: BandAlertsRuntime.waitingForStrap,
        ),
        link: const BandSessionSnapshot(linkState: BandLinkState.connecting),
      ).put();

      expect(controller.pageState, BandAlertsPageState.onConnecting);
    });

    test('on with a connect phase and no link state is connecting', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          runtime: BandAlertsRuntime.waitingForStrap,
        ),
        phase: BandConnectPhase.authenticating,
      ).put();

      expect(controller.pageState, BandAlertsPageState.onConnecting);
    });

    test('on and waiting with no link attempt is disconnected', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          runtime: BandAlertsRuntime.waitingForStrap,
        ),
      ).put();

      expect(controller.pageState, BandAlertsPageState.disconnected);
    });

    test('on and busy with no link attempt is disconnected', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            enabled: true,
            allowedPackages: {'com.whatsapp'},
          ),
          runtime: BandAlertsRuntime.busy,
        ),
      ).put();

      expect(controller.pageState, BandAlertsPageState.disconnected);
    });
  });

  group('appsState', () {
    test('none with no suggested app allowed', () {
      final controller = BandAlertsFixture().put();

      expect(controller.selectedApps, 0);
      expect(controller.appsState, AllowedAppsState.none);
    });

    test('some with one suggested app allowed', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(allowedPackages: {'com.Slack'}),
        ),
      ).put();

      expect(controller.selectedApps, 1);
      expect(controller.appsState, AllowedAppsState.some);
    });

    test('some ignores packages outside the suggested list', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(allowedPackages: {'com.example'}),
        ),
      ).put();

      expect(controller.selectedApps, 0);
      expect(controller.appsState, AllowedAppsState.none);
    });

    test('all with every suggested app allowed', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: BandAlertsConfig(
            allowedPackages: bandAlertsSuggestedApps.keys.toSet(),
          ),
        ),
      ).put();

      expect(controller.selectedApps, 8);
      expect(controller.appsState, AllowedAppsState.all);
    });
  });

  group('checklist', () {
    test('counts the rows the readiness returns for the config', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(allowedPackages: {'com.whatsapp'}),
          readiness: oneGateMissing,
        ),
      ).put();

      expect(controller.gateCount, 4);
      expect(controller.grantedGates, 3);
      expect(controller.missingGates, 1);
      expect(controller.checklist.last.label, 'At least one app or calls only');
    });

    test('calls only swaps the last row for the calls only row', () {
      final controller = BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(callsOnly: true)),
      ).put();

      expect(controller.gateCount, 3);
      expect(controller.checklist.last.label, 'Calls only selected');
    });
  });

  group('patterns', () {
    test('reads the call pattern and one app pattern from the service', () {
      final controller = BandAlertsFixture().put();

      expect(controller.callPattern, VibrationSlot.incomingCall.defaultPattern);
      expect(
        controller.patternFor('com.whatsapp'),
        VibrationSlot.appAlerts.defaultPattern,
      );
    });
  });

  group('load', () {
    test('starts the service, rechecks permissions and is ready', () async {
      final fixture = BandAlertsFixture();
      final controller = fixture.put();

      // onInit loads once; the explicit load is the second.
      await controller.load();

      verify(() => fixture.alerts.start()).called(2);
      verify(() => fixture.alerts.refreshReadiness()).called(2);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('blocked runtime with every gate granted retries once', () async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(enabled: true, callsOnly: true),
          runtime: BandAlertsRuntime.actionNeeded,
        ),
      );
      when(() => fixture.alerts.retry()).thenAnswer((_) async {
        fixture.alertsRx.value = stateWith(
          config: const BandAlertsConfig(enabled: true, callsOnly: true),
          runtime: BandAlertsRuntime.forwarding,
        );
      });
      final controller = fixture.put();

      await controller.load();
      await controller.load();

      verify(() => fixture.alerts.retry()).called(1);
    });

    test('blocked runtime with a gate still closed does not retry', () async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(enabled: true, callsOnly: true),
          readiness: oneGateMissing,
          runtime: BandAlertsRuntime.actionNeeded,
        ),
      );
      final controller = fixture.put();

      await controller.load();

      verifyNever(() => fixture.alerts.retry());
    });

    test('a failed permission read is failed and keeps the state', () async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(callsOnly: true)),
      );
      fixture.refresh = Completer<void>();
      final controller = fixture.put();

      final load = controller.load();
      fixture.refresh.completeError(StateError('permissions unavailable'));
      await load;

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.pageState, BandAlertsPageState.offReady);
    });

    test('a stale permission read never replaces a newer one', () async {
      final fixture = BandAlertsFixture();
      final oldRefresh = fixture.refresh = Completer<void>();
      final controller = fixture.put();

      final stale = controller.load();
      fixture.refresh = Completer<void>()..complete();
      await controller.load();
      expect(controller.status.value, LoadStatus.ready);

      // The old read fails after the new one finished: it is dropped.
      oldRefresh.completeError(StateError('permissions unavailable'));
      await stale;

      expect(controller.status.value, LoadStatus.ready);
    });
  });

  group('writes', () {
    test('the master switch goes through the service once', () async {
      final fixture = BandAlertsFixture();
      final controller = fixture.put();

      await controller.setEnabled(true);

      expect(fixture.setEnabledCalls, 1);
    });

    test('a second tap while the switch saves shares the open call', () async {
      final fixture = BandAlertsFixture();
      fixture.enabledCall = Completer<bool>();
      final controller = fixture.put();

      final first = controller.setEnabled(true);
      final second = controller.setEnabled(false);
      await Future<void>.delayed(Duration.zero);

      expect(identical(first, second), isTrue);
      expect(fixture.setEnabledCalls, 1);

      fixture.enabledCall.complete(true);
      await first;
    });

    test('after one save ends a new tap sends again', () async {
      final fixture = BandAlertsFixture();
      final controller = fixture.put();

      await controller.setEnabled(true);
      await controller.setEnabled(false);

      expect(fixture.setEnabledCalls, 2);
    });

    test('each write key is guarded on its own', () async {
      final fixture = BandAlertsFixture();
      fixture.enabledCall = Completer<bool>();
      final controller = fixture.put();

      final enabled = controller.setEnabled(true);
      await controller.setForwardCalls(false);

      verify(() => fixture.alerts.setForwardCalls(false)).called(1);
      fixture.enabledCall.complete(true);
      await enabled;
    });

    test('a failed write is logged and frees the guard', () async {
      final fixture = BandAlertsFixture();
      when(() => fixture.alerts.retry()).thenThrow(StateError('strap busy'));
      final controller = fixture.put();

      await controller.retry();

      when(() => fixture.alerts.retry()).thenAnswer((_) async {});
      await controller.retry();
      verify(() => fixture.alerts.retry()).called(2);
    });

    test('every write reaches its service method', () async {
      final fixture = BandAlertsFixture();
      final controller = fixture.put();

      await controller.setCallsOnly(true);
      await controller.togglePackage('com.Slack', true);
      await controller.requestPermissions();
      await controller.retry();

      verify(() => fixture.alerts.setCallsOnly(true)).called(1);
      verify(() => fixture.alerts.togglePackage('com.Slack', true)).called(1);
      verify(() => fixture.alerts.requestPermissions()).called(1);
      verify(() => fixture.alerts.retry()).called(1);
    });
  });
}
