import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// What the last update check found, stored by name.
enum UpdateCheckResult {
  /// The installed app is the newest release.
  upToDate,

  /// A newer release exists.
  available,

  /// The check could not reach the server.
  offline,

  /// The check reached the server but failed.
  failed;

  /// The stored result for [name], or null for a name this build does not
  /// know.
  static UpdateCheckResult? tryFromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}

/// The Updates screen settings kept on the phone: the daily check switch and
/// the last check's instant with its outcome.
///
/// It starts with the daily check on and no last check, so the screen draws
/// "Check every day" on and no "checked" line until one runs.
class UpdateCheckStorage extends GetxService {
  UpdateCheckStorage(this._store)
    : _daily = RxBool(_store.getBool(dailyKey) ?? true),
      _lastCheckedAt = Rxn<DateTime>(
        DateTime.tryParse(_store.getString(lastCheckedKey) ?? '')?.toUtc(),
      ),
      _lastResult = Rxn<UpdateCheckResult>(
        UpdateCheckResult.tryFromName(_store.getString(lastResultKey)),
      );

  final SettingsStore _store;

  static const String dailyKey = 'update_check_daily';
  static const String lastCheckedKey = 'update_check_last_at';
  static const String lastResultKey = 'update_check_last_result';

  final RxBool _daily;
  final Rxn<DateTime> _lastCheckedAt;
  final Rxn<UpdateCheckResult> _lastResult;

  /// The switch as stored (on until turned off), reactive for the view.
  RxBool get daily => _daily;

  /// When the last check ran, as a UTC instant; null before the first or
  /// when the stored value cannot be read.
  Rxn<DateTime> get lastCheckedAt => _lastCheckedAt;

  /// What the last check found; null before the first, or when the stored
  /// name is not one this build knows.
  Rxn<UpdateCheckResult> get lastResult => _lastResult;

  Future<void> setDaily(bool value) => _store.setRx(_daily, dailyKey, value);

  /// Records a finished check at [at] with [result].
  Future<void> recordCheck(UpdateCheckResult result, {DateTime? at}) async {
    final instant = (at ?? DateTime.now()).toUtc();
    await _store.set(lastCheckedKey, instant.toIso8601String());
    await _store.set(lastResultKey, result.name);
    _lastCheckedAt.value = instant;
    _lastResult.value = result;
  }
}
