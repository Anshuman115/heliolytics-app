import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_actions_background.dart';
import 'package:heliolytics/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_actions/controllers/strap_actions_controller.dart';
import '../../support/band_connect_stub.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockBackground extends Mock
    with _ServiceLifecycle
    implements StrapActionsBackgroundService {}

class MockRestart extends Mock
    with _ServiceLifecycle
    implements StrapRestartService {}

class MockPhone extends Mock
    with _ServiceLifecycle
    implements PhoneSettingsService {}

class MockSetup extends Mock
    with _ServiceLifecycle
    implements SetupStateService {}

class MockLease extends Mock implements BandLease {}

/// Noon IST on 14 December 2026.
final DateTime actionsNow = DateTime.utc(2026, 12, 14, 6, 30);

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

StrapActionsBackground backgroundValues({
  bool linked = true,
  bool supported = true,
  int tries = 5,
  int delaySeconds = 8,
}) => StrapActionsBackground(
  linked: linked,
  supported: supported,
  reconnectTries: tries,
  reconnectDelaySeconds: delaySeconds,
);

/// One Strap actions fixture: mocked services, live state values and the
/// controller under test.
class StrapActionsFixture {
  StrapActionsFixture({
    BandSessionSnapshot bandState = linked,
    BandConnectPhase? phase,
    StrapActionsBackground? backgroundState,
    this.strapName = 'HELIO',
    this.strapMac = 'AA:BB:CC:DD:A3:F2',
    int? initialBattery = 84,
    DateTime? initialLastSyncAt,
    this.identityFails = false,
    this.backgroundFails = false,
    this.disconnectFails = false,
    this.openFails = false,
    this.forgetFails = false,
    this.restartFails = false,
    this.restartOutcome = StrapRestartOutcome.accepted,
    this.restartReportsKey = true,
    this.batterySettingsFail = false,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       phaseRx = Rx<BandConnectPhase?>(phase),
       backgroundRx = Rx<StrapActionsBackground?>(
         backgroundState ?? backgroundValues(),
       ),
       battery = initialBattery,
       lastSyncAt = initialLastSyncAt {
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => band.connectPhase).thenReturn(phaseRx);
    when(() => band.batteryStatus).thenReturn(Rxn());
    when(() => band.disconnectedByOwner).thenAnswer((_) => endedByOwner);
    // Every closure reads the fields through `this`, so a test can change a
    // flag after the fixture is built.
    when(() => band.savedStrapName()).thenAnswer((_) async => strapName);
    when(() => band.savedStrapMac()).thenAnswer(
      (_) async => identityFails ? throw StateError('identity') : strapMac,
    );
    when(() => band.savedBattery()).thenAnswer((_) async => battery);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => lastSyncAt);
    stubConnectStrap(band);
    when(() => band.open(any())).thenAnswer((_) async {
      if (openFails) throw const BandUnavailable('open');
      bandRx.value = linked;
      return lease;
    });
    when(() => band.disconnect()).thenAnswer((_) async {
      if (disconnectFails) throw StateError('disconnect');
      endedByOwner = true;
      bandRx.value = unlinked;
    });
    when(() => setup.forgetStrap()).thenAnswer((_) async {
      if (forgetFails) throw StateError('forget');
      strapName = null;
      strapMac = null;
      bandRx.value = unlinked;
    });
    when(() => background.fetch()).thenAnswer((_) async {
      if (backgroundFails) throw StateError('background');
      return backgroundRx.value ?? backgroundValues();
    });
    when(() => background.setLinked(any())).thenAnswer((invocation) async {
      final on = invocation.positionalArguments.first as bool;
      final current = backgroundRx.value ?? backgroundValues();
      backgroundRx.value = StrapActionsBackground(
        linked: on,
        supported: current.supported,
        reconnectTries: current.reconnectTries,
        reconnectDelaySeconds: current.reconnectDelaySeconds,
      );
      return backgroundRx.value!;
    });
    when(() => restart.reportsKey()).thenAnswer((_) async => restartReportsKey);
    when(() => restart.restart()).thenAnswer((_) async {
      if (restartFails) throw StateError('restart');
      // The strap drops the link when it restarts.
      if (restartOutcome == StrapRestartOutcome.accepted ||
          restartOutcome == StrapRestartOutcome.disconnected) {
        bandRx.value = unlinked;
      }
      return restartOutcome;
    });
    when(() => lease.release()).thenReturn(null);
    when(() => phone.openBatteryOptimisation()).thenAnswer((_) async {
      if (batterySettingsFail) throw StateError('settings');
    });
  }

  final MockBand band = MockBand();
  final MockAuth auth = MockAuth();
  final MockBackground background = MockBackground();
  final MockRestart restart = MockRestart();
  final MockPhone phone = MockPhone();
  final MockSetup setup = MockSetup();
  final MockLease lease = MockLease();

  final Rx<BandSessionSnapshot> bandRx;
  final Rx<BandConnectPhase?> phaseRx;
  final Rx<StrapActionsBackground?> backgroundRx;

  String? strapName;
  String? strapMac;
  int? battery;
  DateTime? lastSyncAt;
  bool identityFails;
  bool backgroundFails;
  bool disconnectFails;
  bool openFails;
  bool forgetFails;
  bool restartFails;
  StrapRestartOutcome restartOutcome;
  bool restartReportsKey;
  bool batterySettingsFail;
  bool endedByOwner = false;

  StrapActionsController put() {
    final controller = StrapActionsController(
      band: band,
      auth: auth,
      background: background,
      restartService: restart,
      phone: phone,
      setupState: setup,
      now: () => actionsNow,
      delay: (_) async {},
    );
    Get.put(controller);
    return controller;
  }

  Future<StrapActionsController> putAndLoad() async {
    final controller = put();
    await controller.loaded;
    return controller;
  }
}
