const int istOffsetSec = 5 * 3600 + 30 * 60;


/// Device/catalog roundStart ISO strings are IST wall clock, not UTC.
DateTime parseRoundStartIst(String raw) {
  final cleaned = raw.split('.').first.replaceAll('Z', '');
  final dt = DateTime.parse(cleaned);
  return DateTime.fromMillisecondsSinceEpoch(
    istWallToEpochSec(
          dt.year,
          dt.month,
          dt.day,
          dt.hour,
          dt.minute,
          dt.second,
        ) *
        1000,
    isUtc: true,
  );
}

int istWallToEpochSec(int y, int mo, int d, int h, int mi, int s) =>
    DateTime.utc(
      y,
      mo,
      d,
      h,
      mi,
      s,
    ).subtract(const Duration(hours: 5, minutes: 30)).millisecondsSinceEpoch ~/
    1000;


/// IST calendar date of [now], with no time component.
DateTime istToday({DateTime? now}) {
  final ist = (now ?? DateTime.now()).toUtc().add(
    const Duration(seconds: istOffsetSec),
  );
  return DateTime.utc(ist.year, ist.month, ist.day);
}

/// [instant] as an IST wall-clock DateTime, ignoring the phone timezone.
DateTime istWallClock(DateTime instant) =>
    instant.toUtc().add(const Duration(seconds: istOffsetSec));

/// The IST date [days] before today, ignoring the phone timezone.
DateTime istDaysAgo(int days, {DateTime? now}) {
  final today = istToday(now: now);
  final date = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).subtract(Duration(days: days));
  return date;
}

/// IST wall clock for catalog roundStart (device reports IST, not UTC Z).
String formatRoundStartIst(DateTime utc) {
  final istSec = utc.millisecondsSinceEpoch ~/ 1000 + istOffsetSec;
  final dayNum = istSec ~/ 86400;
  final tod = istSec % 86400;
  final base = DateTime.utc(1970, 1, 1).add(Duration(days: dayNum));
  String p2(int n) => n.toString().padLeft(2, '0');
  final h = tod ~/ 3600;
  final m = (tod % 3600) ~/ 60;
  final s = tod % 60;
  return '${base.year}-${p2(base.month)}-${p2(base.day)}T'
      '${p2(h)}:${p2(m)}:${p2(s)}';
}

