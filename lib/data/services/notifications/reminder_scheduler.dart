import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/notifications/night_window.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

/// What is kept about one reminder's episode. [posted] is true once the phone
/// holds the notification, shown or scheduled for [due].
typedef _Episode = ({
  String episode,
  DateTime from,
  DateTime due,
  bool posted,
});

/// Shows or schedules the reminders that have a [ReminderPost], once per
/// episode, across restarts. A later one is handed to Android's alarm manager,
/// so it comes with the app closed.
class ReminderScheduler {
  ReminderScheduler({
    required SettingsStore store,
    FlutterLocalNotificationsPlugin? plugin,
    NotificationPermission permission = const PlatformNotificationPermission(),
    DateTime Function()? now,
  }) : _store = store,
       _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _permission = permission,
       _now = now ?? DateTime.now;

  static const String nightKey = 'reminder_night_window';

  static String keyFor(Reminder reminder) => 'reminder_${reminder.name}';

  final SettingsStore _store;
  final FlutterLocalNotificationsPlugin _plugin;
  final NotificationPermission _permission;
  final DateTime Function() _now;
  Future<void> _tail = Future<void>.value();

  NightWindow get night => NightWindow.decode(_store.getString(nightKey));

  Future<void> saveNight(NightWindow night) =>
      _store.set(nightKey, night.encode());

  /// Makes [reminder] due from [from] for [episode]. Without [from] the episode
  /// keeps the one it has, or starts after the reminder's delay. It follows a
  /// changed time or night, and is not sent twice.
  Future<void> raise(
    Reminder reminder, {
    required String episode,
    DateTime? from,
  }) => _serial(() => _raise(reminder, episode, from?.toUtc()));

  /// The episode [reminder] is shown, scheduled or waiting for.
  String? episodeOf(Reminder reminder) => _read(reminder)?.episode;

  /// Creates every channel, so its switch is in Android settings before the
  /// first post.
  Future<void> createChannels() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      for (final reminder in Reminder.values) {
        final channel = reminder.channel;
        await android?.createNotificationChannel(
          AndroidNotificationChannel(
            channel.id,
            channel.name,
            description: channel.description,
          ),
        );
      }
    } catch (error) {
      _log('✗ channels not created', error);
    }
  }

  /// Ends the episode and removes what was shown or scheduled for it.
  Future<void> clear(Reminder reminder) => _serial(() => _end(reminder));

  /// Raises [reminder]'s open episode again: one that could not be posted, or
  /// whose night moved.
  Future<void> refresh(Reminder reminder) => _serial(() async {
    final open = _read(reminder);
    if (open == null) return;
    await _raise(reminder, open.episode, open.from);
  });

  Future<void> _raise(
    Reminder reminder,
    String episode,
    DateTime? from,
  ) async {
    final post = reminder.post!;
    final now = _now().toUtc();
    var prior = _read(reminder);
    if (prior != null && prior.episode != episode) {
      await _end(reminder);
      prior = null;
    }
    if (prior != null &&
        prior.posted &&
        !prior.due.isAfter(now) &&
        !await _isPending(post.id)) {
      return;
    }
    final first = from ?? prior?.from ?? now.add(reminder.delay);
    var due = first.isAfter(now) ? first : now;
    if (reminder.waitsForMorning) due = night.deliverAt(due);
    var posted = false;
    if (await _permission.isGranted()) {
      try {
        await _post(reminder, post, due, now);
        posted = true;
      } catch (error) {
        _log('✗ ${reminder.name} not posted', error);
      }
    }
    await _store.set(
      keyFor(reminder),
      jsonEncode({
        'episode': episode,
        'from': first.toIso8601String(),
        'due': due.toIso8601String(),
        'posted': posted,
      }),
    );
  }

  Future<void> _post(
    Reminder reminder,
    ReminderPost post,
    DateTime due,
    DateTime now,
  ) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        reminder.channel.id,
        reminder.channel.name,
        channelDescription: reminder.channel.description,
        icon: 'ic_stat_heliolytics',
        onlyAlertOnce: true,
      ),
    );
    if (due.isAfter(now)) {
      await _plugin.zonedSchedule(
        id: post.id,
        title: post.title,
        body: post.body,
        payload: reminder.payload,
        scheduledDate: tz.TZDateTime.from(due, tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } else {
      // Showing alone would leave an alarm that never fired still waiting.
      await _plugin.cancel(id: post.id);
      await _plugin.show(
        id: post.id,
        title: post.title,
        body: post.body,
        payload: reminder.payload,
        notificationDetails: details,
      );
    }
    _log('${reminder.name} due ${due.toIso8601String()}');
  }

  Future<bool> _isPending(int id) async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return pending.any((request) => request.id == id);
    } catch (error) {
      _log('✗ pending read failed', error);
      return false;
    }
  }

  Future<void> _end(Reminder reminder) async {
    try {
      await _plugin.cancel(id: reminder.post!.id);
    } catch (error) {
      _log('✗ ${reminder.name} not cancelled', error);
      return;
    }
    await _store.remove(keyFor(reminder));
  }

  _Episode? _read(Reminder reminder) {
    final raw = _store.getString(keyFor(reminder));
    if (raw == null) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return (
      episode: json['episode'] as String,
      from: DateTime.parse(json['from'] as String),
      due: DateTime.parse(json['due'] as String),
      posted: json['posted'] as bool,
    );
  }

  Future<void> _serial(Future<void> Function() job) {
    final run = _tail.then((_) => job());
    _tail = run.catchError((Object error) => _log('✗ reminder failed', error));
    return run;
  }

  static void _log(String message, [Object? error]) =>
      AppLogger.instance.log(message, tag: 'reminders', error: error);
}
