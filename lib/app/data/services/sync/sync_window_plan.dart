class SyncWindowPlan {
  final Map<String, DateTime> perTypeSince;
  final List<String> logLines;
  final DateTime? backendDataThrough;

  /// First START per channel job, keyed by part name.
  final Map<String, DateTime> perJobSince;

  /// Types this sync does not request, with the reason; 0x2C runs once per
  /// local day (ticket 122).
  final Map<String, String> skipTypes;

  const SyncWindowPlan({
    required this.perTypeSince,
    this.perJobSince = const {},
    this.skipTypes = const {},
    required this.logLines,
    this.backendDataThrough,
  });
}
