import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/find_strap_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

BandScanHit _hit(String name, int rssi, {String id = 'AA:BB:CC:DD:EE:01'}) =>
    BandScanHit(id: id, name: name, rssi: rssi);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  late SetupTestServices services;

  setUp(() => services = SetupTestServices()..wireScanRow());
  tearDown(() async {
    await services.dispose();
    resetGetx();
  });

  test(
    'the first scan collects named devices and ranks them by signal',
    () async {
      final controller = services.findStrapController();
      controller.onInit();
      expect(controller.state.value, FindStrapState.scanning);

      services.hits.add([
        _hit('Mi Band 7', -82, id: 'AA:BB:CC:DD:EE:02'),
        _hit('Helio Strap ..A3F2', -48),
        _hit('', -40, id: 'AA:BB:CC:DD:EE:03'),
        _hit('Galaxy Watch', -91, id: 'AA:BB:CC:DD:EE:04'),
      ]);
      await _settle();
      services.endScan();
      await _settle();

      expect(controller.state.value, FindStrapState.results);
      expect(controller.devices.map((d) => d.name), [
        'Helio Strap ..A3F2',
        'Mi Band 7',
        'Galaxy Watch',
      ]);
      expect(controller.devices.map((d) => d.isStrap), [true, false, false]);
      expect(controller.devices.map((d) => d.near), [true, false, false]);
      expect(controller.strap?.id, 'AA:BB:CC:DD:EE:01');
      controller.onClose();
      expect(services.stops, greaterThanOrEqualTo(1));
    },
  );

  test('a scan without a strap ends in none found', () async {
    final controller = services.findStrapController();
    controller.onInit();

    services.endScan();
    await _settle();

    expect(controller.state.value, FindStrapState.noneFound);
    expect(controller.devices, isEmpty);
  });

  test('a scan that finds only other watches ends in none found', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([_hit('Mi Band 7', -50)]);
    await _settle();
    services.endScan();
    await _settle();

    expect(controller.state.value, FindStrapState.noneFound);
    expect(controller.devices.single.name, 'Mi Band 7');
    expect(await controller.pickStrap(), isFalse);
  });

  test('a scanner failure shows scan failed', () async {
    final controller = services.findStrapController();
    controller.onInit();

    services.failScan(StateError('Bluetooth is off'));
    await _settle();

    expect(controller.state.value, FindStrapState.scanFailed);
  });

  test('a rescan keeps the old list on screen, then replaces it', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([_hit('Helio Strap ..A3F2', -48)]);
    await _settle();
    services.endScan();
    await _settle();
    expect(controller.state.value, FindStrapState.results);

    unawaited(controller.scan());
    expect(controller.state.value, FindStrapState.scanningAgain);
    expect(controller.devices.single.name, 'Helio Strap ..A3F2');

    services.hits.add([
      _hit('Helio Strap ..BEEF', -60, id: 'AA:BB:CC:DD:EE:09'),
    ]);
    await _settle();
    services.endScan();
    await _settle();

    expect(controller.state.value, FindStrapState.results);
    expect(controller.devices.single.name, 'Helio Strap ..BEEF');
  });

  test('a strap seen at -60 three times stays near through -72 and -73', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([
      _hit('Helio Strap ..A3F2', -60),
      _hit('Helio Strap ..A3F2', -60),
      _hit('Helio Strap ..A3F2', -60),
    ]);
    await _settle();
    services.endScan();
    await _settle();
    expect(controller.devices.single.near, isTrue);

    unawaited(controller.scan());
    services.hits.add([
      _hit('Helio Strap ..A3F2', -72),
      _hit('Helio Strap ..A3F2', -73),
    ]);
    await _settle();
    services.endScan();
    await _settle();

    expect(controller.devices.single.near, isTrue);
  });

  test('a strap seen at -80 three times stays far after one -60', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([
      _hit('Helio Strap ..A3F2', -80),
      _hit('Helio Strap ..A3F2', -80),
      _hit('Helio Strap ..A3F2', -80),
    ]);
    await _settle();
    services.endScan();
    await _settle();
    expect(controller.devices.single.near, isFalse);

    unawaited(controller.scan());
    services.hits.add([_hit('Helio Strap ..A3F2', -60)]);
    await _settle();
    services.endScan();
    await _settle();

    expect(controller.devices.single.near, isFalse);
  });

  test('picking saves the strongest strap with its name', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([
      _hit('Helio Strap ..A3F2', -70),
      _hit('Helio Strap ..BEEF', -50, id: 'AA:BB:CC:DD:EE:09'),
    ]);
    await _settle();
    services.endScan();
    await _settle();

    expect(await controller.pickStrap(), isTrue);
    verify(
      () => services.band.pairWith(
        'AA:BB:CC:DD:EE:09',
        name: 'Helio Strap ..BEEF',
      ),
    ).called(1);
  });

  test('picking without a strap saves nothing', () async {
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([_hit('Mi Band 7', -82)]);
    await _settle();
    services.endScan();
    await _settle();

    expect(await controller.pickStrap(), isFalse);
    verifyNever(() => services.band.pairWith(any(), name: any(named: 'name')));
  });

  test('a failed save reports false and keeps the list', () async {
    when(
      () => services.band.pairWith(any(), name: any(named: 'name')),
    ).thenThrow(StateError('storage'));
    final controller = services.findStrapController();
    controller.onInit();
    services.hits.add([_hit('Helio Strap ..A3F2', -48)]);
    await _settle();
    services.endScan();
    await _settle();

    expect(await controller.pickStrap(), isFalse);
    expect(controller.state.value, FindStrapState.results);
  });
}
