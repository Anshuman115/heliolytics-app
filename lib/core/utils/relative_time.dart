/// `just now`, `12h ago`, `1 day ago`, `3 days ago`; the first hour is
/// `just now`.
String timeAgo(DateTime at, DateTime now) {
  final span = now.difference(at);
  if (span.inHours < 1) return 'just now';
  if (span.inHours < 24) return '${span.inHours}h ago';
  return span.inDays == 1 ? '1 day ago' : '${span.inDays} days ago';
}
