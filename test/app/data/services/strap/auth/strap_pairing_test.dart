import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';

import '../../../../../support/memory_store.dart';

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

class _MockBand extends Mock implements BandSessionService {}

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

  test(
    'forgetting the strap forgets it, then re-reads the key status',
    () async {
      final band = _MockBand();
      var statusReads = 0;
      final seenAtForget = <int>[];
      when(
        () => band.forget(),
      ).thenAnswer((_) async => seenAtForget.add(statusReads));
      final forgetting = ProviderContainer(
        overrides: [
          bandSessionServiceProvider.overrideWithValue(band),
          authKeyStatusProvider.overrideWith((ref) async => ++statusReads > 0),
        ],
      );
      addTearDown(forgetting.dispose);
      await forgetting.read(authKeyStatusProvider.future);

      await forgetting.read(strapPairingProvider).forget();
      await forgetting.read(authKeyStatusProvider.future);

      expect(seenAtForget, [1]);
      expect(statusReads, 2);
    },
  );
}
