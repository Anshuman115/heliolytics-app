class SyncWindowPlan {
  final Map<String, DateTime> perTypeSince;
  final List<String> logLines;
  final DateTime? backendDataThrough;

  const SyncWindowPlan({
    required this.perTypeSince,
    required this.logLines,
    this.backendDataThrough,
  });
}
