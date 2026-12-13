// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockPhoneAlertOptionsService extends Mock
    with _ServiceLifecycle
    implements PhoneAlertOptionsService {}

class MockBandAlertsService extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

class MockBandAlertsCallPattern extends Mock implements BandAlertsCallPattern {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

class MockSetupPermissions extends Mock implements SetupPermissions {}

class MockBandLink extends Mock implements BandLink {}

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
    bool offline = false,
    bool loadFails = false,
    bool saveFails = false,
    bool connected = true,
  }) : optionsValue = optionsState ?? phoneAlertOptions(),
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
    when(() => alerts.callPattern).thenReturn(callPattern);
    when(() => alerts.setForwardCalls(any())).thenAnswer((_) async {});
    when(() => callPattern.setPattern(any())).thenAnswer((_) async {});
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
    when(() => permissions.nearbyStatus()).thenAnswer(
      (_) async => blocked
          ? SetupPermissionStatus.blocked
          : SetupPermissionStatus.granted,
    );
    when(() => permissions.openSettings()).thenAnswer((_) async {});
    when(() => permissions.requestNearby()).thenAnswer((_) async {});
  }

  final PhoneAlertOptions optionsValue;
  final ConnectivityState connectivity;
  late final Rx<BandSessionSnapshot> snapshot;

  final MockPhoneAlertOptionsService options = MockPhoneAlertOptionsService();
  final MockBandAlertsService alerts = MockBandAlertsService();
  final MockBandAlertsCallPattern callPattern = MockBandAlertsCallPattern();
  final MockBandSessionService band = MockBandSessionService();
  final MockVibrationPatternService patterns = MockVibrationPatternService();
  final MockSetupPermissions permissions = MockSetupPermissions();

  Completer<PhoneAlertOptions>? loadGate;
  Completer<void>? saveGate;
  Completer<void>? buzzGate;
  int saves = 0;

  PhoneAlertOptionsController controller() => PhoneAlertOptionsController(
    options: options,
    alerts: alerts,
    band: band,
    patterns: patterns,
    permissions: permissions,
    connectivity: connectivity,
  );

  PhoneAlertOptionsController put() {
    final controller = this.controller();
    Get.put(controller);
    return controller;
  }

  /// Puts the mocked services the binding finds, without a controller.
  void putServicesOnly() {
    Get.put<PhoneAlertOptionsService>(options);
    Get.put<BandAlertsService>(alerts);
    Get.put<BandSessionService>(band);
    Get.put<SetupPermissions>(permissions);
    Get.put(connectivity);
  }

  /// A fixture whose load already answered, for the ready states.
  Future<PhoneAlertOptionsController> loaded() async {
    final controller = put();
    await controller.load();
    return controller;
  }
}
