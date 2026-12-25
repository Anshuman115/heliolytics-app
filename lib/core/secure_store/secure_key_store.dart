import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:heliolytics/data/services/storage/auth_key_store.dart';

class SecureKeyStore implements AuthKeyStore {
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
