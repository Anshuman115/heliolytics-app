import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// The update check's memory: the newest release seen and when it was asked.
class UpdateCheckStorage extends GetxService {
  UpdateCheckStorage(this._store)
    : _daily = RxBool(_store.getBool(dailyKey) ?? true),
      _lastCheckedAt = Rxn<DateTime>(_readTime(_store, lastCheckedKey)),
      _release = Rxn<AppRelease>(_readRelease(_store));

  final SettingsStore _store;

  static const String dailyKey = 'update_check_daily';
  static const String lastCheckedKey = 'update_check_last_at';
  static const String lastTriedKey = 'update_check_tried_at';
  static const String releaseKey = 'update_check_release';

  final RxBool _daily;
  final Rxn<DateTime> _lastCheckedAt;
  final Rxn<AppRelease> _release;

  /// The switch as stored (on until turned off), reactive for the view.
  RxBool get daily => _daily;

  /// When a check last answered, in UTC.
  Rxn<DateTime> get lastCheckedAt => _lastCheckedAt;

  /// When a check last got any reply, in UTC.
  DateTime? get lastTriedAt => _readTime(_store, lastTriedKey);

  Rxn<AppRelease> get release => _release;

  Future<void> setDaily(bool value) => _store.setRx(_daily, dailyKey, value);

  Future<void> recordTry(DateTime at) =>
      _store.set(lastTriedKey, at.toUtc().toIso8601String());

  /// Records an answered check; a null [release] means none is offered.
  Future<void> recordRelease(AppRelease? release, {required DateTime at}) async {
    await recordTry(at);
    await _store.set(lastCheckedKey, at.toUtc().toIso8601String());
    await _store.set(
      releaseKey,
      release == null ? '' : jsonEncode(release.toJson()),
    );
    _lastCheckedAt.value = at.toUtc();
    _release.value = release;
  }

  static DateTime? _readTime(SettingsStore store, String key) =>
      DateTime.tryParse(store.getString(key) ?? '')?.toUtc();

  static AppRelease? _readRelease(SettingsStore store) {
    final stored = store.getString(releaseKey);
    if (stored == null || stored.isEmpty) return null;
    try {
      return AppRelease.fromJson(jsonDecode(stored) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
