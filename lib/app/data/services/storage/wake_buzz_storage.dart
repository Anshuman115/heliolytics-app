import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_alarm.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// Which of the strap's alarms the Wake buzz page is about: its slot on the
/// strap. The alarm itself (time, days, on and smart wake) lives on the strap
/// and is read from it; the phone keeps only this choice, so it survives a
/// reconnect. Null until the user picks one.
class WakeBuzzStorage extends GetxService {
  WakeBuzzStorage(this._store)
    : _alarmIndex = RxnInt(_store.getInt(alarmIndexKey));

  final SettingsStore _store;

  static const String alarmIndexKey = 'wake_buzz_alarm_index';

  final RxnInt _alarmIndex;

  /// The chosen alarm's strap slot, reactive for the page that draws it.
  RxnInt get alarmIndex => _alarmIndex;

  /// The alarm the page is about in [read]: the one the user picked, else the
  /// first on the strap that is on, else the first. Null when nothing has
  /// been read or the strap holds no alarm.
  StrapAlarm? pick(StrapAlarmList? read) {
    if (read == null || read.alarms.isEmpty) return null;
    final picked = _alarmIndex.value;
    final chosen = picked == null ? null : read.alarmAt(picked);
    if (chosen != null) return chosen;
    for (final alarm in read.alarms) {
      if (alarm.enabled) return alarm;
    }
    return read.alarms.first;
  }

  /// Stores the chosen slot and updates the value the page draws.
  Future<void> setAlarmIndex(int index) async {
    await _store.set(alarmIndexKey, index);
    _alarmIndex.value = index;
  }
}
