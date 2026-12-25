import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';

/// Whether the user turned down location for routes, so starting a workout
/// does not ask again by itself.
class RouteLocationStorage extends GetxService {
  RouteLocationStorage(this._store);

  final SettingsStore _store;

  static const String declinedKey = 'route_location_declined';

  bool get declined => _store.getBool(declinedKey) ?? false;

  Future<void> setDeclined() => _store.set(declinedKey, true);
}
