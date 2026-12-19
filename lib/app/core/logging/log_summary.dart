import 'package:heliolytics/app/core/logging/log_record.dart';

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
/// a validated SyncTrace or an `HTTP <METHOD>` summary is emitted.
String safeLogSummary(LogRecord record) {
  final tag = record.tag;
  final prefix = tag != null && _knownTags.contains(tag) ? '[$tag] ' : '';
  final text = record.text;

  if (text.startsWith('run=')) {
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
  for (final token in text.split(RegExp(r'\s+'))) {
    if (token.isEmpty) continue;
    final equals = token.indexOf('=');
    if (equals <= 0 || equals == token.length - 1) return null;
    final key = token.substring(0, equals);
    final value = token.substring(equals + 1);
    if (!_syncKeys.contains(key)) return null;
    if (values.containsKey(key)) return null;
    if (!_validValue(key, value)) return null;
    values[key] = value;
  }
  if (!values.containsKey('run') ||
      !values.containsKey('phase') ||
      !values.containsKey('event')) {
    return null;
  }
  return [
    for (final key in _keyOrder)
      if (values.containsKey(key)) '$key=${values[key]}',
  ].join(' ');
}

String _safeMetadata(String text) {
  final values = <String, String>{};
  for (final token in text.split(RegExp(r'\s+'))) {
    final equals = token.indexOf('=');
    if (equals <= 0 || equals == token.length - 1) continue;
    final key = token.substring(0, equals);
    final value = token.substring(equals + 1);
    if (!_syncKeys.contains(key) || values.containsKey(key)) continue;
    if (!_validValue(key, value)) continue;
    values[key] = value;
  }
  return [
    for (final key in _keyOrder)
      if (values.containsKey(key)) '$key=${values[key]}',
  ].join(' ');
}

bool _validValue(String key, String value) {
  switch (key) {
    case 'run':
      return _run.hasMatch(value);
    case 'phase':
      return _phases.contains(value);
    case 'event':
      return _events.contains(value);
    case 'trigger':
      return _triggers.contains(value);
    case 'link':
      return _links.contains(value);
    case 'lease':
      return _leases.contains(value);
    case 'kind':
      return _kind.hasMatch(value);
    case 'from':
    case 'to':
      return _isoUtc.hasMatch(value) && DateTime.tryParse(value) != null;
    case 'bytes':
    case 'elapsed_ms':
    case 'part':
    case 'stored_rows':
      return _count.hasMatch(value);
    case 'outcome':
      return _outcomes.contains(value);
    case 'reason':
      return _reasons.contains(value);
    case 'receipt':
      return _receipts.contains(value);
    case 'missing':
      final kinds = value.split(',');
      return kinds.isNotEmpty && kinds.every(_kind.hasMatch);
    case 'partial':
    case 'shared_elapsed':
      return value == 'true' || value == 'false';
    default:
      return false;
  }
}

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

const _keyOrder = [
  'run',
  'phase',
  'event',
  'trigger',
  'link',
  'lease',
  'kind',
  'from',
  'to',
  'bytes',
  'elapsed_ms',
  'part',
  'stored_rows',
  'outcome',
  'reason',
  'receipt',
  'missing',
  'partial',
  'shared_elapsed',
];

final Set<String> _syncKeys = _keyOrder.toSet();

const _phases = {'connecting', 'fetching', 'uploading', 'idle'};

const _events = {
  'run_start',
  'phase_start',
  'phase_end',
  'lease',
  'kind_done',
  'kind_skipped',
  'part_receipt',
  'run_end',
};

const _triggers = {'manual', 'automatic', 'setup', 'resend', 'retry_upload'};

const _links = {'disconnected', 'connecting', 'connected', 'error'};

const _leases = {
  'none',
  'sync',
  'strap_config',
  'dump',
  'live_hr',
  'motor_proof',
  'band_alerts',
};

const _outcomes = {
  'complete',
  'empty',
  'rejected',
  'timed_out',
  'incomplete',
  'failed',
  'skipped',
  'accepted',
  'partial',
  'nothing_new',
};

const _receipts = {
  'accepted',
  'partial',
  'refused',
  'request_rejected',
  'blocked',
};

const _reasons = {
  'link_dropped',
  'band_busy',
  'settings',
  'radio_off',
  'permission_missing',
  'not_paired',
  'invalid_address',
  'key_rejected',
  'busy',
  'unreachable',
  'protocol',
  'interrupted',
  'request_rejected',
  'rate_limited',
  'server_busy',
  'client_error',
  'server_error',
  'unauthorized',
  'forbidden',
  'not_found',
  'conflict',
  'destination_changed',
  'session_mismatch',
  'no_data',
  'encoding',
  'local_save',
  'held',
  'unexpected',
  'timeout',
  'network',
  'window_skip',
  'not_offered',
  'module_version',
  'time_limit',
  'fast_charge',
  'other',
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

final RegExp _run = RegExp(r'^[1-9][0-9]{0,9}$');
final RegExp _count = RegExp(r'^[0-9]{1,12}$');
final RegExp _kind = RegExp(
  r'^(?:0x[0-9A-Fa-f]{2}|ch[0-9A-Fa-f]{4}_[0-9A-Fa-f]{2})$',
);
final RegExp _isoUtc = RegExp(
  r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z$',
);
final RegExp _method = RegExp(
  r'^(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)\b',
  caseSensitive: false,
);
final RegExp _word = RegExp(r'[A-Za-z][A-Za-z0-9_]*');
