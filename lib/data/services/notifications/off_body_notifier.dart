import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/notifications/reminder_scheduler.dart';

/// The phone's "Strap is off" note.
abstract interface class OffBodyNotifier {
  Future<void> show();

  Future<void> cancel();
}

class LocalOffBodyNotifier implements OffBodyNotifier {
  LocalOffBodyNotifier(this._reminders);

  final ReminderScheduler _reminders;

  @override
  Future<void> show() => _reminders.raise(Reminder.strapOff, episode: 'off');

  @override
  Future<void> cancel() => _reminders.clear(Reminder.strapOff);
}
