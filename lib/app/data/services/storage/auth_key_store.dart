/// The app's secure key-value store. Every persisted setting goes through it.
abstract class AuthKeyStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}
