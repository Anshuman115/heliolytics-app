import 'package:heliolytics/app/data/models/day_notes.dart';

/// The served note lines a Recovery OpenPencil frame carries. Both rows draw the
/// same hero note, so a frame's text goes in both slots.
DayNotes recoveryNotes(String? text, {String dayKey = '2026-11-30'}) =>
    DayNotes(
      dayKey: dayKey,
      notes: {
        if (text != null) 'day-details.t3-recovery': text,
        if (text != null) 'day-details.recovery-strap-s-read': text,
      },
    );

/// The note each data-note OpenPencil frame draws.
const String recoveryHighNote = 'sleep carried you';
const String recoveryLowNote = 'body is fighting';
