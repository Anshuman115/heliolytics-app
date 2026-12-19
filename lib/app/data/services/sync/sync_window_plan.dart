class SyncWindowPlan {
  final Map<String, DateTime> perTypeSince;
  final List<String> logLines;
  final DateTime? backendDataThrough;

  /// First START per channel job, keyed by part name.
  final Map<String, DateTime> perJobSince;

  /// Types this sync does not request, with the reason; 0x2C runs once per
  /// local day (ticket 122).
  final Map<String, String> skipTypes;

  /// The higher stored 0x05/0x06 transfer mark, repaired for a future value.
  /// A sent workout mark never goes below it, so the server's forward-only
  /// marks converge after a mismatch. Null when neither is stored.
  final DateTime? workoutMarkFloor;

  const SyncWindowPlan({
    required this.perTypeSince,
    this.perJobSince = const {},
    this.skipTypes = const {},
    required this.logLines,
    this.backendDataThrough,
    this.workoutMarkFloor,
  });
}
