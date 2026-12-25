import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';

import '../../../../support/memory_settings.dart';

class _MockBand extends Mock implements BandSessionService {}

class _MockAlerts extends Mock implements BandAlertsService {}

const _mac = 'AA:BB:CC:DD:EE:FF';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel(backgroundLinkChannel);

  late _MockBand band;
  late _MockAlerts alerts;
  late Rx<BandAlertsState> alertsState;

  /// What the OS holds, and how its next prompt ends.
  late bool supported;
  late bool linked;
  late String prompt;

  StrapBackgroundLinkService service() => StrapBackgroundLinkService(
    band: band,
    alerts: alerts,
    settings: testSettings,
  );

  setUp(() {
    supported = true;
    linked = false;
    prompt = 'linked';
    band = _MockBand();
    alerts = _MockAlerts();
    alertsState = Rx<BandAlertsState>(const BandAlertsState());
    when(band.savedStrapMac).thenAnswer((_) async => _mac);
    when(band.isConnectHeld).thenAnswer((_) async => false);
    when(() => band.waitForStrap(any())).thenAnswer((_) async => true);
    when(() => alerts.alerts).thenReturn(alertsState);
    when(alerts.onStrapNear).thenAnswer((_) async {});
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'status':
          return {'supported': supported, 'linked': linked, 'id': null};
        case 'link':
          linked = prompt == 'linked';
          return prompt;
        case 'unlink':
          linked = false;
      }
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a declined prompt shows Declined, also at the next start', () async {
    prompt = 'declined';

    final outcome = await service().link();
    final next = service();
    await next.refresh();

    expect(outcome, BackgroundLinkOutcome.declined);
    expect(next.state.value, BackgroundLinkState.declined);
  });

  test('a prompt that found no strap leaves the link unasked', () async {
    prompt = 'notFound';
    final link = service();

    expect(await link.link(), BackgroundLinkOutcome.notFound);
    expect(link.state.value, BackgroundLinkState.notLinked);
  });

  test('an association removed in Android settings shows on the next read and '
      'stops keeping the link', () async {
    final link = service();
    await link.link();
    expect(link.state.value, BackgroundLinkState.linked);
    verify(() => band.keepLinkedInBackground = true).called(1);

    linked = false;
    await link.refresh();

    expect(link.state.value, BackgroundLinkState.notLinked);
    verify(() => band.keepLinkedInBackground = false).called(1);
  });

  test('a phone without companion support is unavailable', () async {
    supported = false;
    final link = service();

    await link.refresh();

    expect(link.state.value, BackgroundLinkState.unavailable);
  });

  test('Forget drops the association and the declined answer', () async {
    prompt = 'declined';
    final link = service();
    await link.link();
    linked = true;

    await link.forget();
    await link.refresh();

    expect(link.state.value, BackgroundLinkState.notLinked);
  });

  test('a strap the owner disconnected is left alone when seen near', () async {
    when(band.isConnectHeld).thenAnswer((_) async => true);

    await service().onStrapInRange();

    verifyNever(alerts.onStrapNear);
    verifyNever(() => band.waitForStrap(any()));
  });

  test('a strap seen near is waited for when alerts hold no link', () async {
    linked = true;

    await service().onStrapInRange();

    verify(alerts.onStrapNear).called(1);
    verify(() => band.waitForStrap(any())).called(1);
  });

  test('with the link off, a start without a screen takes no link', () async {
    await service().onStrapInRange();

    verifyNever(() => band.waitForStrap(any()));
  });

  test('alerts that already forward keep the link to themselves', () async {
    alertsState.value = const BandAlertsState(
      runtime: BandAlertsRuntime.forwarding,
    );

    await service().onStrapInRange();

    verifyNever(() => band.waitForStrap(any()));
  });
}
