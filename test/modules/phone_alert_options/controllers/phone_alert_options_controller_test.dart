import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../phone_alert_options_test_support.dart'
    show FakePhoneAccess, MockBandAlertsService, bandAlertsMock;

class MockPhoneAlertOptionsService extends Mock
    implements PhoneAlertOptionsService {}

class MockBandSessionService extends Mock implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

class MockSetupPermissions extends Mock implements SetupPermissions {}

class MockBandLink extends Mock implements BandLink {}

Future<void> _noBody(BandLink link) async {}

PhoneAlertOptions _options({
  bool quietOn = true,
  String from = '22:30',
  String to = '07:00',
  bool callsToo = false,
  String callLength = '10s',
  String preset = 'double',
}) => PhoneAlertOptions(
  quietHours: QuietHours(enabled: quietOn, from: from, to: to),
  callsToo: callsToo,
  callBuzz: CallBuzz(length: callLength, pulsed: true),
  appBuzz: AppBuzz(
    preset: preset,
    presets: const {
      'single': [300],
      'double': [300, 600, 300],
      'triple': [300, 600, 300, 600, 300],
      'long': [1200],
    },
    customOnMs: 300,
    customOffMs: 600,
  ),
);

void main() {
  late MockPhoneAlertOptionsService options;
  late MockBandSessionService band;
  late MockVibrationPatternService patterns;
  late MockSetupPermissions permissions;
  late ConnectivityState connectivity;
  late MockBandAlertsService alerts;
  late FakePhoneAccess phoneAccess;
  late Rx<BandSessionSnapshot> snapshot;

  setUpAll(() {
    registerFallbackValue(const PhoneAlertOptions());
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(_noBody);
    registerFallbackValue(MockBandLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(VibrationPattern.forBuzz([300, 600])!);
  });

  setUp(() {
    options = MockPhoneAlertOptionsService();
    band = MockBandSessionService();
    patterns = MockVibrationPatternService();
    permissions = MockSetupPermissions();
    connectivity = ConnectivityState();
    alerts = bandAlertsMock();
    phoneAccess = FakePhoneAccess(SetupPermissionStatus.granted);
    snapshot = Rx(
      const BandSessionSnapshot(linkState: BandLinkState.connected),
    );

    when(() => options.load()).thenAnswer((_) async => _options());
    when(() => options.save(any())).thenAnswer((inv) async {
      return inv.positionalArguments.first as PhoneAlertOptions;
    });
    when(() => band.snapshot).thenAnswer((_) => snapshot);
    when(() => permissions.openSettings()).thenAnswer((_) async {});
  });

  tearDown(resetGetx);

  PhoneAlertOptionsController build() => PhoneAlertOptionsController(
    options: options,
    band: band,
    patterns: patterns,
    permissions: permissions,
    connectivity: connectivity,
    alerts: alerts,
    phoneAccess: phoneAccess,
  );

  Future<PhoneAlertOptionsController> loaded() async {
    final controller = build();
    await controller.load();
    return controller;
  }

  group('states', () {
    test('loading before the read answers', () {
      final gate = Completer<PhoneAlertOptions>();
      when(() => options.load()).thenAnswer((_) => gate.future);
      final controller = build();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.pageState, PhoneAlertPageState.loading);
      gate.complete(_options());
    });

    test('failed when the read throws', () async {
      when(() => options.load()).thenThrow(Exception('boom'));
      final controller = await loaded();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.pageState, PhoneAlertPageState.failed);
    });

    test('phone access blocked wins over editing', () async {
      phoneAccess.current = SetupPermissionStatus.blocked;
      final controller = await loaded();

      expect(controller.pageState, PhoneAlertPageState.phoneAccessBlocked);
    });

    test('editing when the options read and access is allowed', () async {
      final controller = await loaded();

      expect(controller.pageState, PhoneAlertPageState.editing);
      expect(controller.quietFrom.value, '22:30');
      expect(controller.quietTo.value, '07:00');
      expect(controller.quietOn.value, isTrue);
      expect(controller.appBuzz.value, AppBuzzPreset.double);
    });

    test(
      'quiet window invalid when start equals end and quiet is on',
      () async {
        final controller = await loaded();

        controller.setQuietFrom('07:00');
        controller.setQuietTo('07:00');

        expect(controller.sameStartAndEnd, isTrue);
        expect(controller.canSave, isFalse);
        expect(controller.pageState, PhoneAlertPageState.quietWindowInvalid);
        expect(controller.quietMinutes, 0);
      },
    );

    test('saved after a save lands', () async {
      final controller = await loaded();

      await controller.save();

      expect(controller.pageState, PhoneAlertPageState.saved);
    });

    test('save failed when the save throws, keeping the draft', () async {
      when(() => options.save(any())).thenThrow(Exception('nope'));
      final controller = await loaded();
      controller.setQuietTo('06:30');

      await controller.save();

      expect(controller.pageState, PhoneAlertPageState.saveFailed);
      expect(controller.quietTo.value, '06:30');
    });

    test('offline when the phone is offline', () async {
      final controller = await loaded();

      connectivity.offline.value = true;

      expect(controller.pageState, PhoneAlertPageState.offline);
    });

    test('buzz failed when the test runs without a strap', () async {
      snapshot.value = const BandSessionSnapshot(
        linkState: BandLinkState.disconnected,
      );
      final controller = await loaded();

      await controller.testNow();

      expect(controller.pageState, PhoneAlertPageState.buzzFailed);
      verifyNever(() => band.withLink<void>(any(), any()));
    });
  });

  group('rules', () {
    test('quiet minutes wrap past midnight', () async {
      final controller = await loaded();

      expect(controller.quietMinutes, 8 * 60 + 30);

      controller.setQuietFrom('23:00');
      controller.setQuietTo('01:00');

      expect(controller.quietMinutes, 120);
    });

    test('hour dots mark the hours inside the window', () async {
      final controller = await loaded();

      final dots = controller.quietHourDots;

      expect(dots, hasLength(24));
      expect(dots[22], isTrue);
      expect(dots[23], isTrue);
      expect(dots[0], isTrue);
      expect(dots[6], isTrue);
      expect(dots[7], isFalse);
      expect(dots[12], isFalse);
    });

    test('the custom pattern uses the capability steps', () async {
      final controller = await loaded();

      controller.setAppBuzz(AppBuzzPreset.custom);

      expect(controller.testPattern?.onOffMs, [300, 600]);
    });
  });

  group('guards', () {
    test('an older load reply never replaces a newer one', () async {
      final first = Completer<PhoneAlertOptions>();
      final second = Completer<PhoneAlertOptions>();
      var calls = 0;
      when(() => options.load()).thenAnswer((_) {
        calls++;
        return calls == 1 ? first.future : second.future;
      });
      final controller = build();

      final stale = controller.load();
      final fresh = controller.load();
      second.complete(_options(to: '08:00'));
      await fresh;
      first.complete(_options(to: '09:00'));
      await stale;

      expect(controller.quietTo.value, '08:00');
    });

    test('a second save tap returns the open save', () async {
      final gate = Completer<PhoneAlertOptions>();
      when(() => options.save(any())).thenAnswer((_) => gate.future);
      final controller = await loaded();

      final one = controller.save();
      final two = controller.save();

      expect(identical(one, two), isTrue);
      verify(() => options.save(any())).called(1);
      gate.complete(_options());
      await one;
    });

    test('a second test tap returns the open test', () async {
      final gate = Completer<void>();
      when(() => band.withLink<void>(any(), any())).thenAnswer((inv) async {
        final body =
            inv.positionalArguments[1] as Future<void> Function(BandLink);
        await body(MockBandLink());
      });
      when(
        () => patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).thenAnswer((_) => gate.future);
      final controller = await loaded();

      final one = controller.testNow();
      final two = controller.testNow();

      expect(identical(one, two), isTrue);
      gate.complete();
      await one;
      verify(
        () => patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).called(1);
      expect(controller.pageState, PhoneAlertPageState.editing);
    });

    test('retry after a failed save resends the same draft', () async {
      var attempts = 0;
      when(() => options.save(any())).thenAnswer((inv) async {
        attempts++;
        if (attempts == 1) throw Exception('nope');
        return inv.positionalArguments.first as PhoneAlertOptions;
      });
      final controller = await loaded();
      controller.setQuietTo('06:30');

      await controller.save();
      expect(controller.pageState, PhoneAlertPageState.saveFailed);

      await controller.save();

      expect(controller.pageState, PhoneAlertPageState.saved);
      final sent = verify(() => options.save(captureAny())).captured;
      expect(sent, hasLength(2));
      expect((sent.last as PhoneAlertOptions).quietHours?.to, '06:30');
    });

    test('the calls switch saves only the quiet hours choice, once', () async {
      final controller = await loaded();

      await controller.setCallsToo(true);
      await controller.setCallsToo(true);

      final sent = verify(() => options.save(captureAny())).captured;
      expect((sent.single as PhoneAlertOptions).callsToo, isTrue);
      expect(controller.callsToo.value, isTrue);
    });

    test('saving an app buzz leaves the call pattern unchanged', () async {
      await testSettings.set(bandAlertsCallPatternKey, '[500,500]');
      final service = PhoneAlertOptionsService(testSettings);
      final controller = PhoneAlertOptionsController(
        options: service,
        band: band,
        patterns: patterns,
        permissions: permissions,
        connectivity: connectivity,
        alerts: alerts,
        phoneAccess: phoneAccess,
      );
      await controller.load();

      controller.setAppBuzz(AppBuzzPreset.triple);
      await controller.save();

      expect(testSettings.getString(bandAlertsCallPatternKey), '[500,500]');
      expect(service.current.appBuzz?.preset, 'triple');
    });
  });
}
