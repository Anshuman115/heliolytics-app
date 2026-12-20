/// How close a strap appears, from the strength of its advertisements.
enum StrapProximity { near, far }

/// Median dBm at or above which the mark moves to [StrapProximity.near].
const int nearEnterDbm = -70;

/// Median dBm below which a near mark falls back to [StrapProximity.far].
const int farEnterDbm = -75;

/// Number of advertisements kept for the median.
const int proximityWindow = 5;

/// Tracks how close each strap is from its recent advertisement strength.
///
/// OpenPencil draws -48 dBm as near and -82 dBm as far. This tracker uses the
/// median of the last [proximityWindow] advertisements to pick one of those
/// two marks, and it needs [nearEnterDbm] to become near but [farEnterDbm]
/// to stop being near. That 5 dB gap stops the mark from flickering on a
/// noisy link.
class StrapProximityTracker {
  final Map<String, _StrapTrack> _tracks = <String, _StrapTrack>{};

  /// Records [rssi] for [deviceId] and returns the resulting state.
  StrapProximity add(String deviceId, int rssi) {
    final track = _tracks.putIfAbsent(deviceId, _StrapTrack.new);
    track.readings.add(rssi);
    if (track.readings.length > proximityWindow) {
      track.readings.removeAt(0);
    }
    final state = _nextState(track.state, _median(track.readings));
    track.state = state;
    return state;
  }

  /// The last state decided for [deviceId], or null before its first reading.
  StrapProximity? stateOf(String deviceId) => _tracks[deviceId]?.state;

  /// Forgets every device and its readings.
  void clear() => _tracks.clear();
}

class _StrapTrack {
  final List<int> readings = <int>[];
  StrapProximity? state;
}

StrapProximity _nextState(StrapProximity? current, int median) {
  if (current == StrapProximity.near) {
    return median < farEnterDbm ? StrapProximity.far : StrapProximity.near;
  }
  return median >= nearEnterDbm ? StrapProximity.near : StrapProximity.far;
}

int _median(List<int> values) {
  final sorted = List<int>.of(values)..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isEven ? sorted[middle - 1] : sorted[middle];
}
