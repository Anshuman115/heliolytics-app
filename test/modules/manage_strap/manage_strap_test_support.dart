import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/strap_firmware.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/manage_strap/controllers/manage_strap_controller.dart';
import '../../support/band_connect_stub.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockLease extends Mock implements BandLease {}

class MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockAuth extends Mock with _ServiceLifecycle implements AuthKeyStorage {}

class MockSetup extends Mock
    with _ServiceLifecycle
    implements SetupStateService {}

class MockFirmware extends Mock
    with _ServiceLifecycle
    implements StrapFirmwareService {}

/// Registers the values mocktail needs for `any()` matchers.
void registerManageStrapFallbacks() {
  registerFallbackValue(const Duration(seconds: 1));
  registerFallbackValue(BandSessionOp.none);
}

/// 14:30 IST on 11 December 2026.
final DateTime manageNow = DateTime.utc(2026, 12, 11, 9);
final DateTime manageSyncedAt = DateTime.utc(2026, 12, 11, 8, 48);

const StrapFirmware openPencilFirmware = StrapFirmware(
  installedVersion: 'v2.1.8',
  availableVersion: 'v2.2.0',
  downloadBytes: 3400000,
  installMinutes: 4,
  releaseNote: 'Better sleep detection',
  installPct: 58,
);

/// Every service the controller reads, with the values OpenPencil draws.
class ManageStrapHarness {
  ManageStrapHarness({
    this.connected = true,
    this.level = 84,
    this.savedLevel = 84,
    this.name = 'Helio strap',
    this.mac = 'C8:0F:10:5E:A3:F2',
    this.forgetFails = false,
    DateTime? syncedAt,
    StrapFirmware? firmware,
  }) : firmwareValue = firmware ?? openPencilFirmware,
       syncedAt = syncedAt ?? manageSyncedAt {
    bandRx = Rx<BandSessionSnapshot>(
      BandSessionSnapshot(
        linkState: connected
            ? BandLinkState.connected
            : BandLinkState.disconnected,
      ),
    );
    batteryRx = Rxn<StrapBatteryStatus>(
      level == null ? null : StrapBatteryStatus(flags: 0, level: level!),
    );
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => band.batteryStatus).thenReturn(batteryRx);
    when(() => band.scanResults).thenAnswer((_) => scanHits.stream);
    when(() => band.startScan(window: any(named: 'window'))).thenAnswer((
      call,
    ) async {
      scanStarts++;
      await scanGate?.future;
    });
    stubConnectStrap(band);
    when(() => band.open(any())).thenAnswer((_) async {
      connects++;
      return MockLease();
    });
    when(() => band.stopScan()).thenAnswer((_) async {
      scanStops++;
    });
    when(() => band.pairWith(any(), name: any(named: 'name'))).thenAnswer((
      call,
    ) async {
      pairCalls.add((
        mac: call.positionalArguments.first as String,
        name: call.namedArguments[#name] as String?,
      ));
      final gate = pairGate;
      if (gate != null) await gate.future;
    });
    when(() => setup.forgetStrap()).thenAnswer((_) async {
      forgetCalls++;
      final gate = forgetGate;
      if (gate != null) await gate.future;
      if (forgetFails) throw StateError('forget failed');
      events.add('forget');
    });
    when(() => auth.readName()).thenAnswer((_) async => name);
    when(() => auth.readMac()).thenAnswer((_) async => mac);
    when(() => auth.readBattery()).thenAnswer((_) async => savedLevel);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => this.syncedAt);
    when(() => auth.saveName(any())).thenAnswer((call) async {
      final value = call.positionalArguments.first as String;
      savedNames.add(value);
      final gate = saveGate;
      if (gate != null) await gate.future;
    });
    when(() => firmwareSvc.fetch()).thenAnswer((_) async => firmwareValue);
    when(() => firmwareSvc.check(at: any(named: 'at'))).thenAnswer((
      call,
    ) async {
      checkCalls.add(call.namedArguments[#at] as DateTime);
      final gate = checkGate;
      if (gate != null) await gate.future;
      return firmwareValue;
    });
    when(() => firmwareSvc.install()).thenAnswer((_) async {
      installCalls++;
      final gate = installGate;
      if (gate != null) await gate.future;
      return const StrapFirmware(installedVersion: 'v2.2.0', installPct: 100);
    });
    connectivity = ConnectivityState();
  }

  final MockBand band = MockBand();
  final MockAuth auth = MockAuth();
  final MockSetup setup = MockSetup();
  final MockFirmware firmwareSvc = MockFirmware();
  final StreamController<List<BandScanHit>> scanHits =
      StreamController<List<BandScanHit>>.broadcast();

  late final Rx<BandSessionSnapshot> bandRx;
  late final Rxn<StrapBatteryStatus> batteryRx;
  late final ConnectivityState connectivity;

  final bool connected;
  final int? level;
  final int? savedLevel;
  final String? name;
  final String? mac;
  final StrapFirmware firmwareValue;

  final List<String> savedNames = <String>[];
  final List<DateTime> checkCalls = <DateTime>[];
  final List<({String mac, String? name})> pairCalls =
      <({String mac, String? name})>[];
  int scanStarts = 0;
  int connects = 0;

  /// Holds a scan window open; without it a scan ends at once.
  Completer<void>? scanGate;
  int scanStops = 0;
  int installCalls = 0;
  int forgetCalls = 0;
  final bool forgetFails;
  final DateTime syncedAt;

  /// What happened, in order.
  final List<String> events = <String>[];

  Completer<void>? saveGate;
  Completer<void>? checkGate;
  Completer<void>? installGate;
  Completer<void>? pairGate;
  Completer<void>? forgetGate;

  /// Registers the controller the way the binding does and returns it.
  ManageStrapController put({Duration? scanWindow}) =>
      Get.put<ManageStrapController>(controller(scanWindow: scanWindow));

  ManageStrapController controller({Duration? scanWindow}) =>
      ManageStrapController(
        band: band,
        auth: auth,
        connectivity: connectivity,
        firmware: firmwareSvc,
        now: () => manageNow,
        setupState: setup,
        scanWindow: scanWindow ?? const Duration(seconds: 15),
      );
}
