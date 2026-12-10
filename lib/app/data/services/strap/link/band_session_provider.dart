import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

final bandSessionTransportProvider = Provider<BandSession>(
  (ref) => BandSession(),
);

/// The only construction site of [BandSessionService].
final bandSessionServiceProvider = Provider<BandSessionService>((ref) {
  final service = BandSessionService(
    session: ref.read(bandSessionTransportProvider),
    auth: ref.read(authKeyStorageProvider),
    radio: ref.read(bandRadioProvider),
    scanner: const PlatformBandScanner(),
  );
  ref.onDispose(() => service.onDelete());
  return service;
});

/// Old screens' view of [BandSessionService] until Riverpod is removed
/// (ticket 105).
class BandSessionNotifier extends Notifier<BandSessionSnapshot> {
  late BandSessionService _service;

  @override
  BandSessionSnapshot build() {
    ref.keepAlive();
    _service = ref.read(bandSessionServiceProvider);
    final sub = _service.snapshot.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return _service.snapshot.value;
  }

  Future<BandLease> open(BandSessionOp op) => _service.open(op);

  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) => _service.withLink(op, body);

  Future<void> onAppResumed() => _service.onAppResumed();

  Future<void> onAppPaused() => _service.onAppPaused();
}

final bandSessionProvider =
    NotifierProvider<BandSessionNotifier, BandSessionSnapshot>(
      BandSessionNotifier.new,
    );
