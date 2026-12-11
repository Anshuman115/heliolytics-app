import 'package:heliolytics/app/data/models/today_layout.dart';

/// The words the Edit Today sheet and its page states draw.
abstract final class EditTodayCopy {
  static const String sheetTitle = 'Edit Today';
  static const String cancel = 'Cancel';
  static const String done = 'Done';
  static const String saving = 'Saving';
  static const String subtitle = 'Pin two. Drag to order.';

  static const String topCard = 'TOP CARD';
  static const String alwaysFirst = 'Always first';
  static const String pinned = 'PINNED';
  static const String pinCardHere = 'Pin a card here';
  static const String rest = 'THE REST \u00b7 BY TIME OF DAY';
  static const String pinShow = 'Pin \u00b7 Show';
  static const String pin = 'Pin';
  static const String pinnedChip = 'Pinned';
  static const String full = 'Full';
  static const String twoPinned = 'Two pinned. Unpin one.';
  static const String recovery = 'Recovery';

  static const String allHidden = 'All hidden';
  static const String onlyRecoveryShows = 'Only Recovery shows.';
  static const String showCards = 'Show cards';
  static const String justTheNumber = 'just the number';
  static const String edit = 'Edit';
  static const String todaySaved = 'Today saved';

  static const String couldNotSave = 'Couldn\'t save';
  static const String keptOnThisPhone = 'Kept on this phone.';
  static const String retry = 'Retry';

  static const String menuPin = 'Pin under top card';
  static const String menuHide = 'Hide from Today';
  static const String menuEdit = 'Edit Today';

  static String pinnedCount(int pinned) => 'Pinned $pinned of 2';

  static String cardLabel(TodayCardId id) => switch (id) {
    TodayCardId.sleep => 'Sleep',
    TodayCardId.load => 'Load',
    TodayCardId.body => 'Body',
    TodayCardId.day => 'Day',
    TodayCardId.stress => 'Stress',
  };
}
