class SyncWindowPlan {
  final Map<String, DateTime> perTypeSince;
  final List<String> logLines;
  final DateTime? backendDataThrough;

  /// First START per channel job, keyed by part name.
  final Map<String, DateTime> perJobSince;

  const SyncWindowPlan({
    required this.perTypeSince,
    this.perJobSince = const {},
    required this.logLines,
    this.backendDataThrough,
  });
}
