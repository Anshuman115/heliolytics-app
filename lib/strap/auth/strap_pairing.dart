import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/strap/auth/auth_key_status_provider.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';

/// The writes that pair a strap with the app.
class StrapPairing {
  StrapPairing(this._ref);

  final Ref _ref;

  AuthKeyStorage get _storage => _ref.read(authKeyStorageProvider);

  Future<void> saveAuthKey(String key) async {
    await _storage.save(key);
    _ref.invalidate(authKeyStatusProvider);
  }

  /// Setup stays pending until the first sync has been uploaded.
  Future<void> beginPairing(String mac) async {
    await _storage.markSetupPending();
    await _storage.saveMac(mac);
  }
}

final strapPairingProvider = Provider<StrapPairing>(StrapPairing.new);
