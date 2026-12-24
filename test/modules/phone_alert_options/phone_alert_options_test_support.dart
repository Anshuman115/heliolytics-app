// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockPhoneAlertOptionsService extends Mock
    with _ServiceLifecycle
    implements PhoneAlertOptionsService {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

class MockSetupPermissions extends Mock implements SetupPermissions {}

class MockBandLink extends Mock implements BandLink {}

class MockBandAlertsService extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

/// The phone permission: [current] is what a read sees, [answer] what a
/// request returns.
class FakePhoneAccess extends PhoneAccess {
  FakePhoneAccess(this.current) : answer = current;

  SetupPermissionStatus current;
  SetupPermissionStatus answer;
  int requests = 0;

  @override
  Future<SetupPermissionStatus> status() async => current;

  @override
  Future<SetupPermissionStatus> request() async {
    requests++;
    return current = answer;
  }
}

/// A loaded band alerts service whose call forwarding switch saves.
MockBandAlertsService bandAlertsMock({bool forwardCalls = true}) {
  final service = MockBandAlertsService();
  final state = BandAlertsState(
    config: BandAlertsConfig(forwardCalls: forwardCalls),
    isLoading: false,
  ).obs;
  when(() => service.alerts).thenReturn(state);
  when(service.start).thenReturn(null);
  when(() => service.setForwardCalls(any())).thenAnswer((inv) async {
    state.value = state.value.copyWith(
      config: state.value.config.copyWith(
        forwardCalls: inv.positionalArguments.first as bool,
      ),
    );
  });
  return service;
}

Future<void> _noBody(BandLink link) async {}

PhoneAlertOptions phoneAlertOptions({
  bool quietOn = true,
  String from = '22:30',
  String to = '07:00',
  bool callsToo = false,
  String callLength = '10s',
  bool pulsed = true,
  String preset = 'double',
}) => PhoneAlertOptions(
  quietHours: QuietHours(enabled: quietOn, from: from, to: to),
  callsToo: callsToo,
  callBuzz: CallBuzz(length: callLength, pulsed: pulsed),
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

void registerPhoneAlertFallbacks() {
  registerFallbackValue(const PhoneAlertOptions());
  registerFallbackValue(BandSessionOp.none);
  registerFallbackValue(_noBody);
  registerFallbackValue(MockBandLink());
  registerFallbackValue(VibrationSlot.appAlerts);
  registerFallbackValue(VibrationPattern.forBuzz([300, 600])!);
}

/// One Phone alert options fixture: mocked services, a gated load, and the
/// controller under test put into GetX.
class PhoneAlertFixture {
  PhoneAlertFixture({
    PhoneAlertOptions? optionsState,
    bool blocked = false,
    bool forwardCalls = true,
    bool offline = false,
    bool loadFails = false,
    bool saveFails = false,
    bool connected = true,
  }) : optionsValue = optionsState ?? phoneAlertOptions(),
       alerts = bandAlertsMock(forwardCalls: forwardCalls),
       phoneAccess = FakePhoneAccess(
         blocked
             ? SetupPermissionStatus.blocked
             : SetupPermissionStatus.granted,
       ),
       connectivity = ConnectivityState() {
    connectivity.offline.value = offline;
    snapshot = Rx(
      BandSessionSnapshot(
        linkState: connected
            ? BandLinkState.connected
            : BandLinkState.disconnected,
      ),
    );
    when(() => options.load()).thenAnswer((_) async {
      if (loadFails) throw Exception('load failed');
      final gate = loadGate;
      if (gate != null) await gate.future;
      return optionsValue;
    });
    when(() => options.save(any())).thenAnswer((inv) async {
      final gate = saveGate;
      if (gate != null) await gate.future;
      if (saveFails) throw Exception('save failed');
      saves++;
      return inv.positionalArguments.first as PhoneAlertOptions;
    });
    when(() => band.snapshot).thenAnswer((_) => snapshot);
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
    ).thenAnswer((_) async {
      final gate = buzzGate;
      if (gate != null) await gate.future;
    });
    when(() => permissions.openSettings()).thenAnswer((_) async {});
  }

  final PhoneAlertOptions optionsValue;
  final ConnectivityState connectivity;
  final MockBandAlertsService alerts;
  final FakePhoneAccess phoneAccess;
  late final Rx<BandSessionSnapshot> snapshot;

  final MockPhoneAlertOptionsService options = MockPhoneAlertOptionsService();
  final MockBandSessionService band = MockBandSessionService();
  final MockVibrationPatternService patterns = MockVibrationPatternService();
  final MockSetupPermissions permissions = MockSetupPermissions();

  Completer<PhoneAlertOptions>? loadGate;
  Completer<void>? saveGate;
  Completer<void>? buzzGate;
  int saves = 0;

  PhoneAlertOptionsController controller() => PhoneAlertOptionsController(
    options: options,
    band: band,
    patterns: patterns,
    permissions: permissions,
    connectivity: connectivity,
    alerts: alerts,
    phoneAccess: phoneAccess,
  );

  PhoneAlertOptionsController put() {
    final controller = this.controller();
    Get.put(controller);
    return controller;
  }

  /// Puts the mocked services the binding finds, without a controller.
  void putServicesOnly() {
    Get.put<PhoneAlertOptionsService>(options);
    Get.put<BandSessionService>(band);
    Get.put<SetupPermissions>(permissions);
    Get.put(connectivity);
    Get.put<BandAlertsService>(alerts);
  }

  /// A fixture whose load already answered, for the ready states.
  Future<PhoneAlertOptionsController> loaded() async {
    final controller = put();
    await controller.load();
    return controller;
  }
}
