const int istOffsetSec = 5 * 3600 + 30 * 60;

/// The IST minute of the day when a night may be over. Before it, a missing
/// night has not happened yet.
const int wakingStartMin = 5 * 60;

/// The IST minute of the day when the morning check-in closes.
const int wakingEndMin = 12 * 60;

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

/// How far into its IST day [instant] is, from 0 to 1.
double dayFraction(DateTime instant) {
  final wall = istWallClock(instant);
  return (wall.hour * 60 + wall.minute) / (24 * 60);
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

