import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';

import 'fake_band_radio.dart';
import 'fake_band_scanner.dart';
import 'memory_settings.dart';
import 'memory_store.dart';

/// A strap link whose live heart rate needs no strap.
class FakeLiveHrLink extends BandLink {
  FakeLiveHrLink() : super((_) {});

  final bpm = StreamController<int>.broadcast();
  int stops = 0;

  @override
  bool get isCommsReady => true;

  @override
  Future<Stream<int>> startLiveHeartRate() async => bpm.stream;

  @override
  Future<void> stopLiveHeartRate() async => stops++;
}

/// A session that connects to [FakeLiveHrLink] after [gate], or fails the
/// first [failConnects] attempts as unreachable.
class FakeLiveHrSession extends BandSession {
  FakeLiveHrSession({this.failConnects = 0});

  int failConnects;
  FakeLiveHrLink? current;
  Completer<void>? gate;

  @override
  BandLink? get link => current;

  @override
  bool get isReady => current != null;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    await gate?.future;
    if (failConnects > 0) {
      failConnects--;
      return const BandConnectFailed(BandFailure.unreachable);
    }
    return BandConnected(current ??= FakeLiveHrLink());
  }

  @override
  Future<void> disconnect() async => current = null;
}

/// A real band session service and live HR service over [session].
Future<(BandSessionService, LiveHrService)> liveHrRig(
  FakeLiveHrSession session,
) async {
  final auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
  await auth.save('0102030405060708090a0b0c0d0e0f10');
  await auth.saveMac('AA:BB:CC:DD:EE:FF');
  final band = BandSessionService(
    session: session,
    auth: auth,
    radio: FakeBandRadio(),
    scanner: FakeBandScanner(),
  );
  return (band, LiveHrService(band: band));
}
