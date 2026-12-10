import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';

import '../../../../modules/strap/controllers/strap_health_config_provider_test.dart' show MemoryStore;

class _CountingSession extends BandSession {
  int disconnects = 0;

  @override
  Future<void> disconnect() async => disconnects++;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) => throw UnimplementedError();
}

void main() {
  late ProviderContainer container;
  late _CountingSession session;

  setUp(() {
    session = _CountingSession();
    container = ProviderContainer(
      overrides: [
        authKeyStoreProvider.overrideWithValue(MemoryStore()),
        bandSessionTransportProvider.overrideWithValue(session),
      ],
    );
    addTearDown(container.dispose);
  });

  test('saving an auth key disconnects the current link', () async {
    await container
        .read(strapPairingProvider)
        .saveAuthKey('0102030405060708090a0b0c0d0e0f10');

    expect(session.disconnects, 1);
  });

  test('beginning pairing disconnects the current link', () async {
    await container
        .read(strapPairingProvider)
        .beginPairing('AA:BB:CC:DD:EE:FF');

    expect(session.disconnects, 1);
  });
}
