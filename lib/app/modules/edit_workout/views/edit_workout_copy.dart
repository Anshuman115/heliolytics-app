// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';

/// The words, formats and icons of the Edit workout states.
abstract final class EditWorkoutCopy {
  static const String trimCaption = 'TRIM START AND END';
  static const String trimTitle = 'Trim workout';
  static const String recorded = 'RECORDED';
  static const String keeps = 'KEEPS';
  static const String dragHint =
      'Drag the handles. Nothing recorded is deleted.';

  static const String addCaption = 'ADD A WORKOUT';
  static const String addTitle = 'When was it?';
  static const String sport = 'Sport';
  static const String day = 'Day';

  static const String suggestedCaption = 'SUGGESTED';
  static const String suggestedTitle = 'Looks like a workout';

  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String saveAgain = 'Save again';
  static const String retry = 'Retry';
  static const String notAWorkout = 'Not a workout';
  static const String saveIt = 'Save it';

  static const String deleteTitle = 'Delete this workout?';
  static const String deleteBody = 'It leaves the cloud too. No undo.';
  static const String delete = 'Delete';
  static const String keepIt = 'Keep it';
  static const String undo = 'Undo';

  static const String couldNotSave = "Couldn't save";
  static const String cloudDidNotAnswer = "Cloud didn't answer";
  static const String workoutWord = 'Workout';

  static const String trimmedPrefix = 'Trimmed to ';
  static const String addedToast = 'Workout added';
  static const String deletedToast = 'Workout deleted';

  static const String dash = '\u2014';
  static const String rangeSeparator = '\u2013';
  static const String middleDot = '\u00b7';

  static final DateFormat _dayMonth = DateFormat('EEE d MMM');

  /// `7:12` on the IST wall clock, in the chosen 12 h or 24 h format.
  static String clock(DateTime instant) =>
      formatWallClock(istWallClock(instant), padHour: false);

  /// `7:12–7:50`.
  static String rangeText(DateTime? start, DateTime? end) {
    if (start == null || end == null) return dash;
    return '${clock(start)}$rangeSeparator${clock(end)}';
  }

  /// `38:04`.
  static String durationText(DateTime? start, DateTime? end) {
    if (start == null || end == null) return dash;
    return formatClockDuration(end.difference(start).inSeconds);
  }

  /// `4 min` from a span in minutes.
  static String minutesText(int minutes) => '$minutes min';

  /// `avg 142 bpm`.
  static String avgText(int bpm) => 'avg $bpm bpm';

  /// `42 min · avg 148 bpm`, or just the minutes when no heart rate answered.
  static String suggestionFacts(int minutes, int? avgBpm) {
    final span = minutesText(minutes);
    if (avgBpm == null) return span;
    return '$span $middleDot ${avgText(avgBpm)}';
  }

  /// `121 bpm · Zone 2`.
  static String bpmZone(int bpm, int zone) =>
      '$bpm bpm $middleDot Zone $zone';

  /// `At 7:15`.
  static String atText(DateTime instant) => 'At ${clock(instant)}';

  /// `Trimmed to 7:12`.
  static String trimmedToast(DateTime? start) =>
      start == null ? trimmedPrefix.trim() : '$trimmedPrefix${clock(start)}';

  /// `Mon 30 Nov`.
  static String dayLabel(String dayKey) {
    try {
      return _dayMonth.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  /// The sport icon OpenPencil draws for the add and suggestion sheets.
  static IconData sportIcon(String? sportId, {String? sportName}) {
    final id = sportId ?? '';
    final sport = id.isEmpty ? null : sportById(id);
    final name = (sportName ?? sport?.name ?? '').toLowerCase();
    if (id == 'yoga' || name.contains('yoga') || name.contains('pilates')) {
      return TdIcons.flower2;
    }
    if (id.contains('cycling') ||
        id == 'spin_bike' ||
        name.contains('cycl') ||
        name.contains('bike') ||
        name.contains('ride')) {
      return TdIcons.bike;
    }
    if (id == 'strength' ||
        id == 'core' ||
        id == 'free_training' ||
        name.contains('strength') ||
        name.contains('weight')) {
      return TdIcons.dumbbell;
    }
    if (id.contains('walk') || name.contains('walk')) {
      return TdIcons.personStanding;
    }
    if (sport?.family == SportFamily.mindBody) return TdIcons.flower2;
    return TdIcons.footprints;
  }
}
