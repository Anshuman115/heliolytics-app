import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/data/services/sync/sync_trace_vocabulary.dart';

/// The longest exported summary for one entry.
const int maxLogSummaryChars = 500;

/// The text file the Logs page shares. Timestamp and level are kept for every
/// retained entry, in newest-first order. The message is never copied raw:
/// [safeLogSummary] emits only validated metadata, a validated tag and known
/// event words.
String buildLogExportText(
  List<LogRecord> entries, {
  required DateTime exportedAt,
}) {
  final buffer = StringBuffer()
    ..write('Heliolytics logs\n')
    ..write('Exported: ${exportedAt.toUtc().toIso8601String()}\n')
    ..write('Entries: ${entries.length} (newest first)\n')
    ..write('----\n');
  for (final entry in entries) {
    final level = entry.levelLabel.padRight(5);
    buffer.write(
      '${entry.at.toUtc().toIso8601String()} $level '
      '${safeLogSummary(entry)}\n',
    );
  }
  return buffer.toString();
}

/// A fail-closed export summary. Unknown free-form text never passes through:
/// only a validated tag, fixed event words, validated `key=value` diagnostics,
/// a validated SyncTrace line (`sync run=...`) or an `HTTP <METHOD>` summary
/// is emitted.
String safeLogSummary(LogRecord record) {
  final tag = record.tag;
  final prefix = tag != null && _knownTags.contains(tag) ? '[$tag] ' : '';
  final text = record.text;

  if (text.startsWith('$syncTraceWord $syncTraceRunKey=')) {
    final trace = _parseSyncTrace(text);
    return _cap('$prefix${trace ?? 'trace withheld'}');
  }

  final method = _httpMethod(text);
  if (method != null) return _cap('${prefix}HTTP $method');

  final words = _eventWords(text);
  final metadata = _safeMetadata(text);
  if (words.isEmpty && metadata.isEmpty) {
    return _cap('${prefix}event recorded');
  }
  final parts = <String>[...words];
  if (metadata.isNotEmpty) parts.add(metadata);
  return _cap('$prefix${parts.join(' ')}');
}

String _cap(String value) => value.length <= maxLogSummaryChars
    ? value
    : '${value.substring(0, maxLogSummaryChars)} [truncated]';

String? _parseSyncTrace(String text) {
  final values = <String, String>{};
  final tokens = text.split(RegExp(r'\s+')).where((token) => token.isNotEmpty);
  // The line is `sync run=<n> ...`: the word is fixed, every other token a
  // validated key/value pair.
  for (final token in tokens.skip(1)) {
    final equals = token.indexOf('=');
    if (equals <= 0 || equals == token.length - 1) return null;
    final key = token.substring(0, equals);
    final value = token.substring(equals + 1);
    if (!isSyncTraceKey(key)) return null;
    if (values.containsKey(key)) return null;
    if (!isValidSyncTraceValue(key, value)) return null;
    values[key] = value;
  }
  if (!syncTraceRequiredKeys.every(values.containsKey)) return null;
  return _ordered(values);
}

String _safeMetadata(String text) {
  final values = <String, String>{};
  for (final token in text.split(RegExp(r'\s+'))) {
    final equals = token.indexOf('=');
    if (equals <= 0 || equals == token.length - 1) continue;
    final key = token.substring(0, equals);
    final value = token.substring(equals + 1);
    if (!isSyncTraceKey(key) || values.containsKey(key)) continue;
    if (!isValidSyncTraceValue(key, value)) continue;
    values[key] = value;
  }
  return _ordered(values);
}

String _ordered(Map<String, String> values) => [
  for (final key in syncTraceKeyOrder)
    if (values.containsKey(key)) '$key=${values[key]}',
].join(' ');

String? _httpMethod(String text) {
  final match = _method.firstMatch(text);
  return match?.group(1)?.toUpperCase();
}

List<String> _eventWords(String text) {
  final seen = <String>{};
  final words = <String>[];
  for (final match in _word.allMatches(text)) {
    final word = match.group(0)!.toLowerCase();
    if (_safeWords.contains(word) && seen.add(word)) {
      words.add(word);
      if (words.length == 6) break;
    }
  }
  return words;
}

/// Tags AppLogger writes. An unknown bracketed prefix is treated as data and
/// dropped, so free-form text cannot ride through the tag.
const _knownTags = {
  'Heliolytics',
  'about',
  'activity',
  'all-metrics',
  'app',
  'appearance',
  'auth-key',
  'backup',
  'badges',
  'band_alert_patterns',
  'band_alerts',
  'band_alerts_call_pattern',
  'band_alerts_fwd',
  'band_alerts_patterns',
  'band_alerts_platform',
  'band_alerts_prefs',
  'band_session',
  'body',
  'cache',
  'data-export',
  'day',
  'diagnostics',
  'dump',
  'edit-today',
  'edit_workout',
  'flutter_error',
  'goals',
  'goals_and_bests',
  'health-metrics',
  'help',
  'hr_zones',
  'hrv_detail',
  'http',
  'live_hr',
  'manage-strap',
  'morning_summary',
  'night',
  'phone_alert_options',
  'platform_error',
  'preferences',
  'profile',
  'recovery',
  'settings',
  'setup',
  'sleep_edit',
  'sleep_plan',
  'sleep_score',
  'strap',
  'strap_health_config',
  'stress',
  'sync',
  'today',
  'trends',
  'updates',
  'wake_buzz',
  'wind_down',
  'workouts',
  'you',
  'zepp-sign-in',
};

const _safeWords = {
  'accepted',
  'blocked',
  'busy',
  'cancelled',
  'canceled',
  'cleared',
  'complete',
  'completed',
  'connected',
  'connecting',
  'denied',
  'disconnected',
  'done',
  'empty',
  'error',
  'failed',
  'failure',
  'fetched',
  'finished',
  'granted',
  'incomplete',
  'partial',
  'paused',
  'permission',
  'queued',
  'read',
  'ready',
  'rejected',
  'restored',
  'resumed',
  'retry',
  'retrying',
  'saved',
  'skipped',
  'started',
  'stopped',
  'succeeded',
  'success',
  'synced',
  'timeout',
  'unavailable',
  'uploaded',
  'waiting',
  'warning',
  'wrote',
  'written',
};

final RegExp _method = RegExp(
  r'^(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)\b',
  caseSensitive: false,
);
final RegExp _word = RegExp(r'[A-Za-z][A-Za-z0-9_]*');
