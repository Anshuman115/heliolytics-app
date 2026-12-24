/// The page a tapped reminder opens.
enum ReminderPage { strap, healthAlert, today }

/// Every phone reminder. A reminder is sent once per episode, which the caller
/// names; turning one off is Android's notification channel.
///
/// | Reminder | Starts | Cleared by |
/// |---|---|---|
/// | lowBattery | 15 % or less, not charging | charging, or above 15 % |
/// | strapOff | off the wrist | back on the wrist, or charging |
/// | healthAlert | the strap's alert | nothing |
/// | oldSync | no full sync for 24 h | the next full sync |
/// | checkIn | night synced, no check-in | the check-in |
enum Reminder {
  lowBattery(waitsForMorning: false, page: ReminderPage.strap),
  strapOff(
    waitsForMorning: true,
    page: ReminderPage.strap,
    post: ReminderPost(
      id: 3403,
      channelId: 'strap_off_body',
      channelName: 'Off-body reminder',
      channelDescription: 'Strap is off',
      title: 'Strap is off',
      body: 'Put it on to keep tracking.',
    ),
  ),
  healthAlert(waitsForMorning: false, page: ReminderPage.healthAlert),
  oldSync(
    waitsForMorning: true,
    page: ReminderPage.strap,
    post: ReminderPost(
      id: 3430,
      channelId: 'old_sync_reminder',
      channelName: 'Sync reminder',
      channelDescription: 'No full sync for a day',
      title: 'Sync your strap',
      body: 'No full sync for over a day.',
    ),
  ),
  checkIn(
    waitsForMorning: true,
    page: ReminderPage.today,
    post: ReminderPost(
      id: 3431,
      channelId: 'check_in_reminder',
      channelName: 'Check-in reminder',
      channelDescription: 'How do you feel today',
      title: 'How do you feel?',
      body: 'Last night has synced. Add your check-in.',
    ),
  );

  const Reminder({
    required this.waitsForMorning,
    required this.page,
    this.post,
  });

  final bool waitsForMorning;
  final ReminderPage page;

  /// What `ReminderScheduler` shows; null for the reminders with their own
  /// notifier.
  final ReminderPost? post;

  static const String _payloadPrefix = 'reminder:';

  String get payload => '$_payloadPrefix$name';

  static Reminder? fromPayload(String? payload) =>
      payload == null || !payload.startsWith(_payloadPrefix)
      ? null
      : values.asNameMap()[payload.substring(_payloadPrefix.length)];
}

class ReminderPost {
  const ReminderPost({
    required this.id,
    required this.channelId,
    required this.channelName,
    required this.channelDescription,
    required this.title,
    required this.body,
  });

  final int id;
  final String channelId;
  final String channelName;
  final String channelDescription;
  final String title;
  final String body;
}
