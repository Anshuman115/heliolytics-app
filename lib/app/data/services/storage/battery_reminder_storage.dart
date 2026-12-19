import 'dart:convert';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// Where a low-battery episode stands: armed (nothing owed), pending (a
/// reminder is committed but not yet recorded as posted) or issued.
enum BatteryEpisodePhase { armed, pending, issued }

/// One strap's low-battery episode with the last reading that was applied.
class BatteryEpisode {
  const BatteryEpisode({
    required this.number,
    required this.phase,
    required this.lastLevel,
    required this.lastCharging,
    required this.observedAt,
  });

  /// Counts reminders for this strap; the notification id derives from it.
  final int number;
  final BatteryEpisodePhase phase;
  final int lastLevel;

  /// Null when the strap did not say, which is unknown and not "unplugged".
  final bool? lastCharging;
  final DateTime observedAt;

  BatteryEpisode copyWith({
    int? number,
    BatteryEpisodePhase? phase,
    int? lastLevel,
    bool? lastCharging,
    DateTime? observedAt,
  }) => BatteryEpisode(
    number: number ?? this.number,
    phase: phase ?? this.phase,
    lastLevel: lastLevel ?? this.lastLevel,
    lastCharging: lastCharging,
    observedAt: observedAt ?? this.observedAt,
  );

  Map<String, Object?> toJson() => {
    'number': number,
    'phase': phase.name,
    'level': lastLevel,
    'charging': lastCharging,
    'at': observedAt.toUtc().toIso8601String(),
  };

  static BatteryEpisode? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final phase = BatteryEpisodePhase.values.asNameMap()[raw['phase']];
    final at = DateTime.tryParse('${raw['at']}');
    final number = raw['number'];
    final level = raw['level'];
    if (phase == null || at == null || number is! int || level is! int) {
      return null;
    }
    return BatteryEpisode(
      number: number,
      phase: phase,
      lastLevel: level,
      lastCharging: raw['charging'] as bool?,
      observedAt: at.toUtc(),
    );
  }
}

/// The per-strap low-battery episodes kept on the phone, so one low spell
/// gives one reminder across restarts.
class BatteryReminderStorage {
  BatteryReminderStorage(this._store);

  final SettingsStore _store;

  static String keyFor(String strapId) => 'battery_episode_$strapId';

  /// The stored episode; null when none exists or the value is unreadable.
  BatteryEpisode? read(String strapId) {
    final raw = _store.getString(keyFor(strapId));
    if (raw == null) return null;
    try {
      return BatteryEpisode.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  Future<void> write(String strapId, BatteryEpisode episode) =>
      _store.set(keyFor(strapId), jsonEncode(episode.toJson()));

  /// Forgets the episode, for when the strap is forgotten.
  Future<void> clearFor(String strapId) => _store.remove(keyFor(strapId));
}
