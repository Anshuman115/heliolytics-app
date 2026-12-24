import 'package:heliolytics/data/services/strap/battery/low_battery_copy.dart';

/// The page a tapped reminder opens.
enum ReminderPage { strap, healthAlert, today }

/// Every phone reminder. A reminder is sent once per episode, which the caller
/// names; turning one off is Android's notification channel.
///
/// | Reminder | Starts | Cleared by |
/// |---|---|---|
/// | lowBattery | 15 % or less, not charging | charging, or above 15 % |
/// | strapOff | 15 min off the wrist | back on the wrist, or charging |
/// | healthAlert | the strap's alert | nothing |
/// | oldSync | no full sync for 24 h | the next full sync |
/// | checkIn | 1 h after wake (else 09:00), before 12:00 | the check-in |
enum Reminder {
  lowBattery(
    waitsForMorning: false,
    page: ReminderPage.strap,
    channel: ReminderChannel(
      id: 'strap_low_battery',
      name: LowBatteryCopy.channelName,
      description: LowBatteryCopy.channelDescription,
    ),
  ),
  strapOff(
    waitsForMorning: true,
    delay: Duration(minutes: 15),
    page: ReminderPage.strap,
    channel: ReminderChannel(
      id: 'strap_off_body',
      name: 'Off-body reminder',
      description: 'Strap is off',
    ),
    post: ReminderPost(
      id: 3403,
      title: 'Strap is off',
      body: 'Put it on to keep tracking.',
    ),
  ),
  healthAlert(
    waitsForMorning: false,
    page: ReminderPage.healthAlert,
    channel: ReminderChannel(
      id: 'strap_health_alerts',
      name: 'Health alerts',
      description: 'Alerts from your strap',
    ),
  ),
  oldSync(
    waitsForMorning: true,
    page: ReminderPage.strap,
    channel: ReminderChannel(
      id: 'old_sync_reminder',
      name: 'Sync reminder',
      description: 'No full sync for a day',
    ),
    post: ReminderPost(
      id: 3430,
      title: 'Sync your strap',
      body: 'No full sync for over a day.',
    ),
  ),
  checkIn(
    waitsForMorning: true,
    page: ReminderPage.today,
    channel: ReminderChannel(
      id: 'check_in_reminder',
      name: 'Check-in reminder',
      description: 'How do you feel today',
    ),
    post: ReminderPost(
      id: 3431,
      title: 'How do you feel?',
      body: "Add today's check-in.",
    ),
  );

  const Reminder({
    required this.waitsForMorning,
    required this.page,
    required this.channel,
    this.delay = Duration.zero,
    this.post,
  });

  final bool waitsForMorning;
  final ReminderPage page;
  final ReminderChannel channel;

  /// How long a new episode must last before it is sent.
  final Duration delay;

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

class ReminderChannel {
  const ReminderChannel({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

class ReminderPost {
  const ReminderPost({
    required this.id,
    required this.title,
    required this.body,
  });

  final int id;
  final String title;
  final String body;
}
