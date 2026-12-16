import 'dart:io' show HttpDate;
import 'dart:math' as math;

/// The first wait after a failed upload.
const Duration uploadBackoffBase = Duration(seconds: 30);

/// The longest wait between automatic upload attempts.
const Duration uploadBackoffCap = Duration(minutes: 30);

/// A server asking for a longer wait than this is treated as asking for this.
const Duration uploadRetryAfterMax = Duration(hours: 24);

/// How long to wait before automatic attempt number [failures] + 1, after
/// [failures] failures in a row (at least 1): 30 s doubling to 30 min, spread
/// by plus or minus 20 per cent with [random], and never above the cap.
Duration uploadBackoff(int failures, math.Random random) {
  final doublings = (failures < 1 ? 0 : failures - 1).clamp(0, 16);
  final base = uploadBackoffBase.inMilliseconds * (1 << doublings);
  final capped = math.min(base, uploadBackoffCap.inMilliseconds);
  final jittered = (capped * (0.8 + 0.4 * random.nextDouble())).round();
  return Duration(
    milliseconds: math.min(jittered, uploadBackoffCap.inMilliseconds),
  );
}

/// The wait a `Retry-After` header asks for: whole seconds, or an HTTP date
/// counted from [now]. Null when [raw] is absent or unreadable.
Duration? parseRetryAfter(String? raw, DateTime now) {
  final text = raw?.trim();
  if (text == null || text.isEmpty) return null;
  final seconds = int.tryParse(text);
  final Duration wait;
  if (seconds != null) {
    if (seconds < 0) return null;
    wait = Duration(seconds: math.min(seconds, uploadRetryAfterMax.inSeconds));
  } else {
    final DateTime at;
    try {
      at = HttpDate.parse(text);
    } on Exception {
      return null;
    }
    final ahead = at.difference(now);
    wait = ahead.isNegative
        ? Duration.zero
        : (ahead > uploadRetryAfterMax ? uploadRetryAfterMax : ahead);
  }
  return wait;
}
