import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_blue_plus_platform_interface/flutter_blue_plus_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

const _mac = 'AA:BB:CC:DD:EE:FF';
const _id = DeviceIdentifier(_mac);

/// The phone's Bluetooth plugin, driven by the test.
base class _Phone extends FlutterBluePlusPlatform {
  final _connections = StreamController<BmConnectionStateResponse>.broadcast();
  final _services = StreamController<BmDiscoverServicesResult>.broadcast();
  final connects = <BmConnectRequest>[];
  int disconnects = 0;
  int discoveries = 0;

  @override
  Stream<BmConnectionStateResponse> get onConnectionStateChanged =>
      _connections.stream;

  @override
  Stream<BmDiscoverServicesResult> get onDiscoveredServices => _services.stream;

  @override
  Future<BmBluetoothAdapterState> getAdapterState(
    BmBluetoothAdapterStateRequest request,
  ) async => BmBluetoothAdapterState(adapterState: BmAdapterStateEnum.on);

  @override
  Future<bool> connect(BmConnectRequest request) async {
    connects.add(request);
    return true;
  }

  @override
  Future<bool> disconnect(BmDisconnectRequest request) async {
    disconnects++;
    return false;
  }

  @override
  Future<bool> discoverServices(BmDiscoverServicesRequest request) async {
    discoveries++;
    return true;
  }

  void connected() => _connections.add(
    BmConnectionStateResponse(
      remoteId: _id,
      connectionState: BmConnectionStateEnum.connected,
      disconnectReasonCode: null,
      disconnectReasonString: null,
    ),
  );

  void disconnected(int reason) => _connections.add(
    BmConnectionStateResponse(
      remoteId: _id,
      connectionState: BmConnectionStateEnum.disconnected,
      disconnectReasonCode: reason,
      disconnectReasonString: '',
    ),
  );

  void noServices() => _services.add(
    BmDiscoverServicesResult(
      remoteId: _id,
      services: const [],
      success: true,
      errorCode: 0,
      errorString: '',
    ),
  );
}

Future<void> _settle() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Low-power mode of [BandLink] over the real flutter_blue_plus Dart code.
void main() {
  final phone = _Phone();
  final device = BluetoothDevice.fromId(_mac);

  setUpAll(() async {
    FlutterBluePlusPlatform.instance = phone;
    await FlutterBluePlus.adapterState.first;
  });

  setUp(() {
    phone
      ..connects.clear()
      ..disconnects = 0
      ..discoveries = 0;
  });

  Future<BandFailure?> connect(BandLink link) =>
      link.connectAndAuth(mac: _mac, authKey: Uint8List(16));

  test('waits with autoConnect, then sets the link up once', () async {
    var returns = 0;
    final link = BandLink((_) {})..onInRange = () => returns++;
    final result = connect(link);
    await _settle();

    expect(phone.connects.single.autoConnect, isTrue);
    expect(device.isAutoConnectEnabled, isTrue);
    expect(phone.discoveries, 0);
    expect(returns, 0);

    phone.connected();
    await _settle();
    expect(returns, 1);
    expect(phone.discoveries, 1);

    phone.noServices();
    expect(await result, BandFailure.protocol);
    expect(link.strapAnswered, isTrue);
    expect(link.wentSilent, isFalse);

    await link.disconnect();
    expect(device.isAutoConnectEnabled, isFalse);
    phone.disconnected(0);
    await _settle();
  });

  test('disconnect ends the wait and switches autoConnect off', () async {
    final link = BandLink((_) {})..onInRange = () => fail('not in range');
    final result = connect(link);
    await _settle();

    await link.disconnect();

    expect(await result, BandFailure.interrupted);
    expect(phone.disconnects, 1);
    expect(device.isAutoConnectEnabled, isFalse);
    expect(link.strapAnswered, isFalse);
  });

  test('a low-power link that drops does not reconnect by itself', () async {
    final link = BandLink((_) {})..onInRange = () {};
    final result = connect(link).then<Object?>((f) => f, onError: (e) => e);
    await _settle();
    phone.connected();
    await _settle();

    phone.disconnected(8);
    await result;
    await _settle();

    expect(link.wentSilent, isTrue);
    expect(phone.disconnects, 1);
    expect(device.isAutoConnectEnabled, isFalse);
  });
}
