/// The app's secure key-value store. It holds only secrets: the server
/// token, the strap auth key, the strap address and the saved upload record
/// that names it. Every other setting goes through `SettingsStore`.
abstract class AuthKeyStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}
