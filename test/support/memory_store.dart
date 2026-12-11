import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// In-memory [AuthKeyStore] for tests that need no secure storage.
class MemoryStore implements AuthKeyStore {
  final data = <String, String>{};

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> delete(String key) async => data.remove(key);
}
