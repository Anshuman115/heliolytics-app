/// Where an activity came from, read from its server record id.
///
/// The backend's id families:
/// - manual `man_` plus 16 lowercase hex characters;
/// - phone `act_` plus 16 lowercase hex characters;
/// - strap `w` plus unix seconds;
/// - auto `u` plus unix seconds. A kept auto session keeps its `u` id and
///   becomes a workout kind.
///
/// `source`, heart rate and `hasDetail` do not identify the origin. A phone
/// copy that has not reached the server has no id, so its page passes
/// [localPhoneCopy].
enum ActivityOrigin { manual, phone, strap, auto, generic }

/// The origin of [id], or [ActivityOrigin.generic] when the id is absent or
/// from a family this app does not know.
ActivityOrigin activityOrigin({String? id, bool localPhoneCopy = false}) {
  if (localPhoneCopy) return ActivityOrigin.phone;
  final value = id?.trim() ?? '';
  if (value.isEmpty) return ActivityOrigin.generic;
  if (_hexAfter(value, 'man_')) return ActivityOrigin.manual;
  if (_hexAfter(value, 'act_')) return ActivityOrigin.phone;
  if (_digitsAfter(value, 'w')) return ActivityOrigin.strap;
  if (_digitsAfter(value, 'u')) return ActivityOrigin.auto;
  return ActivityOrigin.generic;
}

/// True for [prefix] followed by exactly 16 lowercase hex characters.
bool _hexAfter(String value, String prefix) {
  if (!value.startsWith(prefix)) return false;
  final rest = value.substring(prefix.length);
  if (rest.length != 16) return false;
  for (final unit in rest.codeUnits) {
    final digit = unit >= 0x30 && unit <= 0x39;
    final lower = unit >= 0x61 && unit <= 0x66;
    if (!digit && !lower) return false;
  }
  return true;
}

/// True for [prefix] followed by one or more decimal digits.
bool _digitsAfter(String value, String prefix) {
  if (!value.startsWith(prefix)) return false;
  final rest = value.substring(prefix.length);
  if (rest.isEmpty) return false;
  for (final unit in rest.codeUnits) {
    if (unit < 0x30 || unit > 0x39) return false;
  }
  return true;
}

/// The words each origin shows. The id rule above is the only place origin is
/// decided; these getters are the only place it becomes copy.
extension ActivityOriginCopy on ActivityOrigin {
  /// The Activity page's header word.
  String get activityWord => switch (this) {
    ActivityOrigin.manual => 'Manual',
    ActivityOrigin.phone => 'Phone',
    ActivityOrigin.strap => 'Workout',
    ActivityOrigin.auto => 'Auto session',
    ActivityOrigin.generic => 'Workout',
  };

  /// The Summary page's header word, or null when the span stands alone.
  String? get summaryWord => switch (this) {
    ActivityOrigin.manual => 'Manual',
    ActivityOrigin.phone => 'Phone',
    _ => null,
  };

  /// True only when the strap recorded the session, so strap-specific copy is
  /// true. A kept auto session is not a strap recording.
  bool get isStrap => this == ActivityOrigin.strap;

  /// The no-detail block's body.
  String get noDetailBody => switch (this) {
    ActivityOrigin.manual => 'No trace for a manual entry.',
    ActivityOrigin.strap => 'The strap logged a session, not a trace.',
    _ => 'Only the session summary was saved.',
  };

  /// The no-heart-rate block's body.
  String get noHrBody => isStrap
      ? 'The strap skipped this one.'
      : 'No readings for this workout.';

  /// The Summary no-heart-rate banner's subtitle.
  String get noHrBanner => isStrap
      ? 'Strap off or out of range'
      : 'No readings for this workout';
}
