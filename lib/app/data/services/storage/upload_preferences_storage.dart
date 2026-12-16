import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The two upload choices kept on the phone: whether uploads wait for Wi-Fi,
/// and whether a sync sends its nights as soon as it finishes. Both start on,
/// as the Upload queue page draws them.
class UploadPreferencesStorage extends GetxService {
  UploadPreferencesStorage(this._store)
    : _wifiOnly = RxBool(_store.getBool(wifiOnlyKey) ?? true),
      _afterSync = RxBool(_store.getBool(afterSyncKey) ?? true);

  final SettingsStore _store;

  static const String wifiOnlyKey = 'upload_wifi_only';
  static const String afterSyncKey = 'upload_after_sync';

  final RxBool _wifiOnly;
  final RxBool _afterSync;

  /// Whether uploads wait while the phone is on mobile data.
  RxBool get wifiOnly => _wifiOnly;

  /// Whether an automatic sync sends what it fetched at once.
  RxBool get afterSync => _afterSync;

  Future<void> setWifiOnly(bool value) =>
      _store.setRx(_wifiOnly, wifiOnlyKey, value);

  Future<void> setAfterSync(bool value) =>
      _store.setRx(_afterSync, afterSyncKey, value);
}
