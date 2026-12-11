import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';

/// The words the Today Moments and Check-in frames put around their numbers.
abstract final class TodayMomentsCopy {
  static const String wakingCaption = 'RECOVERY · WAKING';
  static const String middayCaption = 'ENERGY · MIDDAY';
  static const String workoutCaption = 'WORKOUT TIME';
  static const String duringCaption = 'RUNNING · LIVE';
  static const String afterCaption = 'AFTER YOUR RUN';
  static const String eveningCaption = 'YOUR DAY';
  static const String nightCaption = 'NIGHT';

  static const String checkInCaption = 'HOW DO YOU FEEL?';
  static const String youFeltCaption = 'YOU FELT';
  static const String notScored = 'Not scored';
  static const String savedPrefix = 'Saved';
  static const String edit = 'Edit';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String notSaved = 'Not saved';
  static const String retry = 'Retry';
  static const String saving = 'Saving…';
  static const String sendsWhenOnline = 'Sends when online';
  static const String bodyThisMorning = 'BODY THIS MORNING';
  static const String bodyToday = 'BODY TODAY';
  static const String lastNight = 'LAST NIGHT';
  static const String heartRate = 'HEART RATE';
  static const String latest = 'Latest';
  static const String steps = 'STEPS';
  static const String goalPrefix = 'Goal';
  static const String aheadOfUsual = 'Ahead of your usual';
  static const String goalMet = 'Goal met';
  static const String energy = 'ENERGY';
  static const String load = 'LOAD';
  static const String trimp = 'TRIMP';
  static const String toRecover = 'TO RECOVER';
  static const String readyBy = 'Ready by';
  static const String now = 'Now';
  static const String recovered = 'Recovered';
  static const String yourWeek = 'YOUR WEEK';
  static const String weekOf = 'Week 1 of 7';
  static const String stick = 'Solid night';
  static const String bpm = 'bpm';
  static const String bpmNow = 'bpm now';
  static const String left = 'left';
  static const String plan = 'Plan';
  static const String asleepBy = 'asleep by';
  static const String usually = 'Usually';
  static const String startRun = 'Start run';
  static const String other = 'Other';
  static const String yourUsualRun = 'Your usual run';
  static const String phoneGps = 'Phone GPS';
  static const String distance = 'Distance';
  static const String kcal = 'Kcal';
  static const String avgBpm = 'Avg bpm';
  static const String openRun = 'Open run';
  static const String pause = 'Pause';
  static const String distanceNeedsPhone = 'Distance needs the phone with you';
  static const String settling = 'Settling';
  static const String settlingNote = 'settling';
  static const String plenty = 'Plenty';
  static const String plentyLeft = 'plenty left';
  static const String sleepRefilledIt = 'Sleep refilled it';
  static const String sleepRefillsIt = 'Sleep refills it';
  static const String recharged = 'recharged';
  static const String drained = 'drained';
  static const String belowUsual = 'Below your usual';
  static const String aboveUsual = 'Above your usual';
  static const String goodMorning = 'good morning';

  /// `1 Poor` to `5 Great`.
  static const List<(int, String)> scale = [
    (1, 'Poor'),
    (2, 'Low'),
    (3, 'OK'),
    (4, 'Good'),
    (5, 'Great'),
  ];

  static String scaleLabel(int score) =>
      scale.firstWhere((entry) => entry.$1 == score).$2;

  /// `06:55` on the IST wall clock.
  static String clock(DateTime instant) =>
      DateFormat('HH:mm').format(istWallClock(instant));

  /// `Sat`.
  static String weekday(DateTime instant) =>
      DateFormat('EEE').format(istWallClock(instant));

  /// `22:58 – 06:44`.
  static String span(DateTime start, DateTime end) =>
      '${clock(start)} – ${clock(end)}';

  /// `7h 46m`.
  static String duration(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return hours == 0 ? '${rest}m' : '${hours}h ${rest}m';
  }

  /// `42:18`.
  static String runClock(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

  /// `3h 05m` for the walk to bedtime.
  static String countdown(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return '${hours}h ${rest.toString().padLeft(2, '0')}m';
  }

  /// `22:58 – 06:44 · Solid night`.
  static String sleepLine(DateTime start, DateTime end) =>
      '${span(start, end)} · $stick';

  /// `42:18 · 6.1 km · mostly zone 3`.
  static String afterLine(int seconds, double? distanceM, int? zone) {
    final parts = <String>[runClock(seconds)];
    if (distanceM != null) {
      parts.add('${(distanceM / 1000).toStringAsFixed(1)} km');
    }
    if (zone != null) parts.add('mostly zone $zone');
    return parts.join(' · ');
  }

  /// `Run adds about 5,000`.
  static String addsAbout(String sport, int steps) =>
      '$sport adds about ${grouped(steps)}';

  /// `Run adds 3,020`.
  static String adds(String sport, int steps) =>
      '$sport adds ${grouped(steps)}';

  /// `86 · 7h 46m`.
  static String lastNightValue(int? score, int? minutes) {
    final length = minutes == null ? null : duration(minutes);
    if (score == null || length == null) return length ?? '';
    return '$score · $length';
  }

  /// `Last week: 5 of 7 days at goal`.
  static String lastWeekLine(int goalDays) =>
      'Last week: $goalDays of 7 days at goal';

  static String grouped(int? value) {
    if (value == null) return '';
    final text = value.toString();
    final out = StringBuffer();
    for (var index = 0; index < text.length; index++) {
      if (index > 0 && (text.length - index) % 3 == 0) out.write(',');
      out.write(text[index]);
    }
    return out.toString();
  }
}
