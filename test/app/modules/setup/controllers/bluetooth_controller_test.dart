import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/controllers/bluetooth_controller.dart';

class _MockBandSessionService extends Mock implements BandSessionService {}

void main() {
  late _MockBandSessionService band;
  late StreamController<BandRadioState> changes;

  setUp(() {
    band = _MockBandSessionService();
    changes = StreamController<BandRadioState>.broadcast();
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.off);
    when(() => band.bluetoothChanges).thenAnswer((_) => changes.stream);
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await changes.close();
  });

  BluetoothController controller() {
    final c = BluetoothController(band: band);
    addTearDown(c.onClose);
    return c;
  }

  group('Bluetooth', () {
    test('off: the adapter is off', () async {
      final c = controller();

      await c.loadBluetooth();

      expect(c.bluetoothLoad.value, LoadStatus.ready);
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('turned on: the adapter is ready', () async {
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);
      final c = controller();

      await c.loadBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('requesting: the turn-on call is in flight', () async {
      final gate = Completer<void>();
      when(() => band.turnBluetoothOn()).thenAnswer((_) => gate.future);
      final c = controller();
      c.onInit();
      await pumpEventQueue();

      final turningOn = c.turnOnBluetooth();
      expect(c.bluetoothRequesting.value, isTrue);
      expect(c.bluetoothState, SetupBluetoothState.requesting);

      gate.complete();
      await turningOn;
      expect(c.bluetoothState, SetupBluetoothState.off);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('adapter changes move the screen between off and on', () async {
      final c = controller();
      c.onInit();
      await pumpEventQueue();

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);

      changes.add(BandRadioState.off);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('a second turn-on while requesting does nothing', () async {
      final gate = Completer<void>();
      when(() => band.turnBluetoothOn()).thenAnswer((_) => gate.future);
      final c = controller();
      await c.loadBluetooth();

      final first = c.turnOnBluetooth();
      await c.turnOnBluetooth();

      gate.complete();
      await first;
      verify(() => band.turnBluetoothOn()).called(1);
    });

    test('a refused turn-on shows refused until the radio is ready', () async {
      when(
        () => band.turnBluetoothOn(),
      ).thenAnswer((_) async => throw Exception('permission'));
      final c = controller();
      c.onInit();
      await pumpEventQueue();

      await c.turnOnBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.refused);
      expect(c.bluetoothTurnOnFailed.value, isTrue);
      expect(c.bluetoothRequesting.value, isFalse);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('the radio turning on outside the app moves to turned on', () async {
      final c = controller();
      c.onInit();
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.off);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('turning on when the radio is already on ends turned on', () async {
      final c = controller();
      await c.loadBluetooth();
      expect(c.bluetoothState, SetupBluetoothState.off);
      // The adapter went on without a change event reaching the screen.
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);

      await c.turnOnBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
      expect(c.bluetoothRequesting.value, isFalse);
    });

    test('re-reading the adapter picks up a radio that is now on', () async {
      final c = controller();
      await c.loadBluetooth();
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);

      await c.loadBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('a failed adapter read stays off', () async {
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => throw Exception('adapter'));
      final c = controller();

      await c.loadBluetooth();

      expect(c.bluetoothLoad.value, LoadStatus.failed);
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('an adapter change after load updates the state', () async {
      final c = controller();
      c.onInit();
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.off);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('closing the controller stops listening to the adapter', () async {
      final c = BluetoothController(band: band);
      c.onInit();
      await pumpEventQueue();
      expect(changes.hasListener, isTrue);

      c.onClose();

      expect(changes.hasListener, isFalse);
      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.off);
    });
  });
}
