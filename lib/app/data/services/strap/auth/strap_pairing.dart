import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';

class StrapPairing {
  StrapPairing(this._ref);

  final Ref _ref;

  AuthKeyStorage get _storage => _ref.read(authKeyStorageProvider);

  Future<void> saveAuthKey(String key) async {
    await _storage.save(key);
    _ref.invalidate(authKeyStatusProvider);
    await _ref.read(bandSessionServiceProvider).pairingChanged();
  }

  /// Removes the strap's key, address and name from this phone, then
  /// re-reads the key status so the setup gate moves the app to Auth key.
  Future<void> forget() async {
    await _ref.read(bandSessionServiceProvider).forget();
    _ref.invalidate(authKeyStatusProvider);
  }

  /// Setup stays pending until the first sync has been uploaded.
  Future<void> beginPairing(String mac) async {
    await _storage.markSetupPending();
    await _storage.saveMac(mac);
    await _ref.read(bandSessionServiceProvider).pairingChanged();
  }
}

final strapPairingProvider = Provider<StrapPairing>(StrapPairing.new);
