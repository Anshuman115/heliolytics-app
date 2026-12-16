import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// In-memory [AuthKeyStore] for tests that need no secure storage.
///
/// [data] is the backing map; pass one to share or pre-seed it.
class MemoryStore implements AuthKeyStore {
  MemoryStore([Map<String, String>? data]) : data = data ?? <String, String>{};

  final Map<String, String> data;

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> delete(String key) async => data.remove(key);
}
