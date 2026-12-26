import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/journal.dart';

/// The words of the journal: the row on Today, the sheet and the page.
abstract final class JournalCopy {
  static const String title = 'Journal';
  static const String addNote = 'Add a note';
  static const String notSaved = 'Not saved';
  static const String close = 'Close';

  // The sheet.
  static const String allNotes = 'All notes';
  static const String ownTagHint = 'Add your own tag';
  static const String addTag = 'Add tag';
  static const String textHint = 'Anything else about this day';
  static const String save = 'Save';
  static const String saving = 'Saving…';
  static const String discard = 'Discard';
  static const String tagRule =
      'Use up to 24 letters, numbers, spaces or hyphens.';
  static const String tagLimit =
      'A day can have ${JournalRules.maxTags} tags. Remove one to add another.';
  static const String unsavedNote = 'This note is not on your server yet.';
  static const String readFailed =
      'Could not read this day. Saving will try again first.';
  static const String offline =
      'You are offline. The note is kept on this phone. Save it when you are '
      'back online.';
  static const String joined =
      'This day already had a note. Both are here now. Check them and save.';

  static String saveFailed(String reason) =>
      'Not saved. The note is kept on this phone. $reason';

  static String textCount(int length) => '$length of ${JournalRules.maxText}';

  // The page.
  static const String followCaption = 'WHAT TENDS TO FOLLOW';
  static const String followNote =
      'The night after each tag, beside your other nights. It shows a link, '
      'not a cause.';
  static const String waitingCaption = 'NOT ENOUGH NIGHTS YET';
  static const String notesCaption = 'NOTES, LAST 12 MONTHS';
  static const String empty = 'Add a note to see what tends to follow it.';
  static const String noRecentNotes = 'No notes in the last 12 months.';
  static const String removed = 'Note removed';
  static const String notLoaded = 'Not loaded';
  static const String failedCaption = 'JOURNAL';
  static const String followFailed = 'Could not load what tends to follow.';
  static const String tryAgain = 'Try again';
  static const String offlineTitle = 'You are offline';
  static const String savedCopy = 'Showing saved copy';

  static String tag(String tag) => switch (tag) {
    'alcohol' => 'Alcohol',
    'late_meal' => 'Late meal',
    'late_caffeine' => 'Late caffeine',
    'travel' => 'Travel',
    'ill' => 'Ill',
    'stressed' => 'Stressed',
    _ => '${tag[0].toUpperCase()}${tag.substring(1)}',
  };

  static String tags(List<String> tags) => tags.map(tag).join(', ');

  /// One line for a day: its tags, else its text.
  static String line(JournalDay day) =>
      day.tags.isEmpty ? day.text : tags(day.tags);

  static String nights(int count) => count == 1 ? '1 night' : '$count nights';

  static String against(JournalEffect effect) =>
      '${nights(effect.withNights)}, against ${effect.otherNights} '
      '${effect.otherNights == 1 ? 'other' : 'others'}';

  static String waiting(JournalWaiting waiting) =>
      '${waiting.nights} of ${nights(waiting.need)}';

  static String metric(JournalMetric metric) => switch (metric) {
    JournalMetric.hrv => 'HRV',
    JournalMetric.restingHr => 'Resting HR',
    JournalMetric.sleepMins => 'Sleep',
    JournalMetric.sleepScore => 'Sleep score',
    JournalMetric.readiness => 'Recovery',
    JournalMetric.unknown => '',
  };

  /// `8 ms lower`, or `about the same` under half a unit.
  static String change(JournalEffectMetric value) {
    if (value.isEven) return 'about the same';
    final size = value.change.abs().round();
    final up = value.change > 0;
    return switch (value.metric) {
      JournalMetric.hrv => '$size ms ${up ? 'higher' : 'lower'}',
      JournalMetric.restingHr => '$size bpm ${up ? 'higher' : 'lower'}',
      JournalMetric.sleepMins =>
        '${size < 60 ? '$size min' : formatHoursMinutes(size)} '
            '${up ? 'more' : 'less'}',
      _ => '$size ${size == 1 ? 'point' : 'points'} ${up ? 'higher' : 'lower'}',
    };
  }
}
