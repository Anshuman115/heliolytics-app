import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The Updates screen settings kept on the phone: the daily check switch and
/// the last check's instant with its outcome.
///
/// It starts with the daily check on and no last check, so the screen draws
/// "Check every day" on and no "checked" line until one runs.
class UpdateCheckStorage extends GetxService {
  UpdateCheckStorage(this._store);

  final AuthKeyStore _store;

  static const String dailyKey = 'update_check_daily';
  static const String lastCheckedKey = 'update_check_last_at';
  static const String lastResultKey = 'update_check_last_result';

  /// The result the offline state reads: the check could not reach the
  /// server.
  static const String offlineResult = 'offline';

  /// The result the up-to-date state reads.
  static const String upToDateResult = 'up-to-date';

  /// The result an available release reads.
  static const String availableResult = 'available';

  final RxBool _daily = true.obs;
  final Rxn<DateTime> _lastCheckedAt = Rxn<DateTime>();
  final RxnString _lastResult = RxnString();

  /// The switch as stored, reactive for the view.
  RxBool get daily => _daily;

  /// When the last check ran, as a UTC instant; null before the first.
  Rxn<DateTime> get lastCheckedAt => _lastCheckedAt;

  /// What the last check found, one of [offlineResult], [upToDateResult] or
  /// [availableResult]; null before the first.
  RxnString get lastResult => _lastResult;

  /// Reads the stored settings once at startup.
  Future<UpdateCheckStorage> init() async {
    _daily.value = await readDaily();
    _lastCheckedAt.value = await readLastCheckedAt();
    _lastResult.value = await _store.read(lastResultKey);
    return this;
  }

  /// The stored switch; only the off value counts as off.
  Future<bool> readDaily() async => await _store.read(dailyKey) != '0';

  /// The stored instant; a missing or unreadable value is null.
  Future<DateTime?> readLastCheckedAt() async {
    final stored = await _store.read(lastCheckedKey);
    return stored == null ? null : DateTime.tryParse(stored)?.toUtc();
  }

  Future<void> setDaily(bool value) async {
    await _store.write(dailyKey, value ? '1' : '0');
    _daily.value = value;
  }

  /// Records a finished check at [at] with [result].
  Future<void> recordCheck(String result, {DateTime? at}) async {
    final instant = (at ?? DateTime.now()).toUtc();
    await _store.write(lastCheckedKey, instant.toIso8601String());
    await _store.write(lastResultKey, result);
    _lastCheckedAt.value = instant;
    _lastResult.value = result;
  }
}
