import 'package:heliolytics/data/models/day_notes.dart';

/// The served note lines a Recovery OpenPencil frame carries. The row draws the
/// hero note.
DayNotes recoveryNotes(String? text, {String dayKey = '2026-11-30'}) =>
    DayNotes(
      dayKey: dayKey,
      notes: {
        if (text != null) 'day-details.t3-recovery': text,
      },
    );

/// The note each data-note OpenPencil frame draws.
const String recoveryHighNote = 'sleep carried you';
const String recoveryLowNote = 'body is fighting';
