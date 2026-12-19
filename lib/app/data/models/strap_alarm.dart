/// The `flags` bit for per-alarm smart wake.
const int strapAlarmFlagSmartWake = 0x01;

/// The `flags` bit the app does not model; every edit keeps it as read.
const int strapAlarmFlagUnmodelled = 0x02;

/// The `flags` bit for an enabled alarm.
const int strapAlarmFlagEnabled = 0x04;

/// Repeat mask bits: Monday is `0x01`, Sunday `0x40`.
const int strapAlarmWeekdays = 0x1F;
const int strapAlarmWeekend = 0x60;
const int strapAlarmEveryDay = 0x7F;

/// The device's workday calendar, not an eighth weekday.
const int strapAlarmWorkday = 0x80;

/// What the strap reports it supports, read once per connection.
class StrapAlarmCapabilities {
  const StrapAlarmCapabilities({
    required this.version,
    required this.maxCount,
    required this.titles,
    required this.workday,
    required this.smartWake,
  });

  final int version;

  /// How many slots the strap has. A disabled alarm still holds its slot.
  final int maxCount;

  /// Whether a record starts with a zero terminated title.
  final bool titles;

  /// Whether the device workday calendar (`0x80`) can be used.
  final bool workday;

  /// Whether an alarm's smart wake flag can be set.
  final bool smartWake;
}

/// One alarm slot on the strap, as the strap reported it.
class StrapAlarm {
  const StrapAlarm({
    required this.index,
    required this.hour,
    required this.minute,
    required this.repeatMask,
    required this.flags,
    this.title = '',
    this.source = 1,
    this.smartWakeMinutes = 0,
  });

  /// The strap's slot; not the row's place in a time sorted list.
  final int index;
  final int hour;
  final int minute;

  /// `0` repeats never; bits 0 to 6 are Monday to Sunday; `0x80` is the
  /// device workday calendar.
  final int repeatMask;
  final int flags;
  final String title;
  final int source;
  final int smartWakeMinutes;

  bool get enabled => flags & strapAlarmFlagEnabled != 0;

  bool get smartWake => flags & strapAlarmFlagSmartWake != 0;

  /// Local `HH:MM`.
  String get time =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Seven flags, Monday first. The workday calendar reads as Monday to
  /// Friday, the days it usually covers.
  String get daysMask {
    var bits = repeatMask & strapAlarmEveryDay;
    if (bits == 0 && repeatMask & strapAlarmWorkday != 0) {
      bits = strapAlarmWeekdays;
    }
    return maskToDays(bits);
  }

  /// The strap's flags after an edit: the unmodelled bit is kept.
  static int editedFlags(
    int old, {
    required bool smartWake,
    required bool enabled,
  }) =>
      (old & 0xFA) |
      (smartWake ? strapAlarmFlagSmartWake : 0) |
      (enabled ? strapAlarmFlagEnabled : 0);

  /// The repeat mask of seven flags, Monday first.
  static int daysToMask(String daysMask) {
    var mask = 0;
    for (var index = 0; index < 7 && index < daysMask.length; index++) {
      if (daysMask[index] == '1') mask |= 1 << index;
    }
    return mask;
  }

  /// The seven flags of the low seven bits of [mask], Monday first.
  static String maskToDays(int mask) => [
    for (var index = 0; index < 7; index++) mask >> index & 1 == 1 ? '1' : '0',
  ].join();

  StrapAlarm copyWith({int? hour, int? minute, int? repeatMask, int? flags}) =>
      StrapAlarm(
        index: index,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        repeatMask: repeatMask ?? this.repeatMask,
        flags: flags ?? this.flags,
        title: title,
        source: source,
        smartWakeMinutes: smartWakeMinutes,
      );

  @override
  bool operator ==(Object other) =>
      other is StrapAlarm &&
      other.index == index &&
      other.hour == hour &&
      other.minute == minute &&
      other.repeatMask == repeatMask &&
      other.flags == flags &&
      other.title == title &&
      other.source == source &&
      other.smartWakeMinutes == smartWakeMinutes;

  @override
  int get hashCode => Object.hash(
    index,
    hour,
    minute,
    repeatMask,
    flags,
    title,
    source,
    smartWakeMinutes,
  );
}

/// One successful read of the strap's alarm list.
class StrapAlarmList {
  StrapAlarmList({
    required this.capabilities,
    required List<StrapAlarm> alarms,
    required this.readAt,
  }) : alarms = List.unmodifiable(
         [...alarms]..sort((a, b) {
           final byTime = (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute);
           return byTime != 0 ? byTime : a.index - b.index;
         }),
       );

  final StrapAlarmCapabilities capabilities;

  /// Sorted by time for display; the slot is each alarm's identity.
  final List<StrapAlarm> alarms;
  final DateTime readAt;

  StrapAlarm? alarmAt(int index) {
    for (final alarm in alarms) {
      if (alarm.index == index) return alarm;
    }
    return null;
  }

  /// The lowest slot below [StrapAlarmCapabilities.maxCount] no alarm holds;
  /// null when every slot is taken.
  int? get lowestFreeIndex {
    for (var index = 0; index < capabilities.maxCount; index++) {
      if (alarmAt(index) == null) return index;
    }
    return null;
  }
}

/// An alarm the app asks the strap to add. The strap picks the slot: the
/// lowest one free.
class StrapAlarmDraft {
  const StrapAlarmDraft({
    required this.hour,
    required this.minute,
    required this.repeatMask,
    this.enabled = true,
    this.smartWake = false,
  });

  final int hour;
  final int minute;
  final int repeatMask;
  final bool enabled;
  final bool smartWake;
}
