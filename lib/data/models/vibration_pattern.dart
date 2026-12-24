/// Alternating ON/OFF durations in milliseconds for the strap vibration motor.
///
/// Valid means at least one ON/OFF pair, an even count, and every duration
/// within [minMs]..[maxMs]. Every producer (form, storage, defaults) builds one
/// through [tryFrom], so the service never sees an invalid pattern.
class VibrationPattern {
  static const minMs = 10;
  static const maxMs = 10000;

  const VibrationPattern._(this.onOffMs);

  /// Returns null when [onOffMs] is not a valid pattern.
  static VibrationPattern? tryFrom(Iterable<int> onOffMs) {
    final ms = List<int>.unmodifiable(onOffMs);
    if (ms.isEmpty || ms.length.isOdd) return null;
    if (ms.any((v) => v < minMs || v > maxMs)) return null;
    return VibrationPattern._(ms);
  }

  /// Decodes a stored JSON list. Null when [json] is not a valid pattern.
  static VibrationPattern? tryFromJson(Object? json) =>
      json is List ? tryFrom(json.whereType<int>()) : null;

  /// A pattern for one buzz. A list that ends on an on step gets a 0 ms off,
  /// because the strap has to be told when the last pulse stops. Null when a
  /// step before that trailing off is outside the model's range.
  static VibrationPattern? forBuzz(Iterable<int> onOffMs) {
    final ms = [...onOffMs];
    if (ms.isEmpty) return null;
    if (ms.length.isOdd) ms.add(0);
    if (ms.take(ms.length - 1).any((v) => v < minMs || v > maxMs)) {
      return null;
    }
    return VibrationPattern._(List.unmodifiable(ms));
  }

  final List<int> onOffMs;

  int get totalMs => onOffMs.fold(0, (sum, ms) => sum + ms);

  /// How long the strap is busy with one play: the pattern without its last
  /// pause. A test shows as buzzing this long, not just while it is sent.
  Duration get playTime => Duration(milliseconds: totalMs - onOffMs.last);

  @override
  bool operator ==(Object other) =>
      other is VibrationPattern && _sameMs(onOffMs, other.onOffMs);

  @override
  int get hashCode => Object.hashAll(onOffMs);

  static bool _sameMs(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A strap vibration slot: its type id on the pattern endpoint and the pattern
/// the strap starts with.
enum VibrationSlot {
  appAlerts(0x00, VibrationPattern._([300, 600])),
  incomingCall(0x01, VibrationPattern._([300, 200, 600, 2000]));

  const VibrationSlot(this.type, this.defaultPattern);

  final int type;
  final VibrationPattern defaultPattern;
}
