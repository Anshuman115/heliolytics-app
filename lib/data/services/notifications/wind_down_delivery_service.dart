import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/models/wind_down_schedule.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/notifications/notification_response.dart';

/// Delivers the wind down reminder: a phone notification at lights out minus
/// the plan's lead, and a strap alarm at the same time, on the plan's days.
///
/// Both are handed to the phone's alarm manager and to the strap, so they
/// fire with the app closed. The service schedules again at start and on
/// every plan or switch change, and cancels both when the reminder is off or
/// the plan has no night. A phone that denies notifications still gets the
/// strap alarm.
class WindDownDeliveryService extends GetxService {
  WindDownDeliveryService({
    required SleepService sleep,
    required WindDownReminderStorage settings,
    required NotificationPermission notifications,
    required StrapAlarmService alarms,
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? now,
    void Function(String)? log,
  }) : _sleep = sleep,
       _settings = settings,
       _notifications = notifications,
       _alarms = alarms,
       _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _now = now ?? DateTime.now,
       _log = log ?? _defaultLog;

  static void _defaultLog(String line) =>
      AppLogger.instance.log(line, tag: 'wind_down');

  /// The reminder's local notification ids are this plus the weekday.
  static const int notificationIdBase = 3410;
  static const String zoneName = 'Asia/Kolkata';
  static const String channelId = 'wind_down_reminder';
  static const String channelName = 'Wind-down reminder';
  static const String channelDescription = 'A nudge before lights out';
  static const String title = 'Wind-down';

  static String body(String lightsOut) => 'Lights out at $lightsOut';

  final SleepService _sleep;
  final WindDownReminderStorage _settings;
  final NotificationPermission _notifications;
  final StrapAlarmService _alarms;
  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _now;
  final void Function(String) _log;

  final List<StreamSubscription<Object?>> _subs = [];
  Future<void>? _running;
  bool _again = false;

  /// What the phone schedule was last set to, so a repeat changes nothing.
  String? _scheduledKey;

  /// Loads the time zone data and the notification plugin, listens for
  /// plan and switch changes, and schedules once.
  Future<void> start() async {
    _initZones();
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_heliolytics'),
        ),
        onDidReceiveNotificationResponse: onNotificationResponse,
      );
    } catch (error) {
      _log('✗ notification setup failed: $error');
    }
    _subs
      ..add(_settings.enabled.listen((_) => unawaited(sync())))
      ..add(_settings.phoneBuzz.listen((_) => unawaited(sync())))
      ..add(_settings.strapBuzz.listen((_) => unawaited(sync())))
      ..add(_sleep.changes.listen((_) => unawaited(sync())));
    await sync();
  }

  @override
  void onClose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    super.onClose();
  }

  static bool _zonesReady = false;

  static void _initZones() {
    if (_zonesReady) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(zoneName));
    _zonesReady = true;
  }

  /// Brings the phone schedule and the strap alarm in line with the plan and
  /// the switches. Calls that arrive while one runs share one more pass.
  Future<void> sync() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _syncLoop();
  }

  Future<void> _syncLoop() async {
    try {
      do {
        _again = false;
        try {
          await _reconcile();
        } catch (error) {
          _log('✗ wind-down reminder sync failed: $error');
        }
      } while (_again);
    } finally {
      _running = null;
    }
  }

  Future<void> _reconcile() async {
    final enabled = _settings.enabled.value;
    WindDownSchedule? schedule;
    if (enabled) {
      try {
        schedule = WindDownSchedule.fromPlan(await _sleep.fetchPlan());
      } catch (error) {
        // The plan is unknown, not absent: what is scheduled stays.
        _log('✗ plan read failed, reminder left as it is: $error');
        return;
      }
    }
    await _syncNotifications(
      enabled && _settings.phoneBuzz.value ? schedule : null,
    );
    await _syncStrap(enabled && _settings.strapBuzz.value ? schedule : null);
  }

  Future<void> _syncNotifications(WindDownSchedule? schedule) async {
    try {
      final granted = schedule != null && await _notifications.isGranted();
      final key = !granted
          ? 'off'
          : '${schedule.hour}:${schedule.minute}:${schedule.weekdays}:'
                '${schedule.lightsOut}';
      if (key == _scheduledKey) return;
      for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
        await _plugin.cancel(id: notificationIdBase + day);
      }
      if (!granted) {
        _log(
          schedule == null
              ? '• phone reminder cancelled'
              : '• notifications are not allowed: no phone reminder',
        );
        _scheduledKey = key;
        return;
      }
      final zone = tz.getLocation(zoneName);
      final now = tz.TZDateTime.from(_now(), zone);
      for (final day in schedule.weekdays) {
        final at = _nextOccurrence(now, day, schedule);
        await _plugin.zonedSchedule(
          id: notificationIdBase + day,
          title: title,
          body: body(schedule.lightsOut),
          scheduledDate: at,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              channelDescription: channelDescription,
              icon: 'ic_stat_heliolytics',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
        _log(
          '• phone reminder set: weekday $day, ${schedule.hour}:'
          '${schedule.minute.toString().padLeft(2, '0')}',
        );
      }
      _scheduledKey = key;
    } catch (error) {
      _log('✗ phone reminder failed: $error');
    }
  }

  /// The first time after [now] that is [weekday] at the schedule's clock
  /// time, in the reminder's zone.
  tz.TZDateTime _nextOccurrence(
    tz.TZDateTime now,
    int weekday,
    WindDownSchedule schedule,
  ) {
    var at = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      schedule.hour,
      schedule.minute,
    );
    while (at.weekday != weekday || !at.isAfter(now)) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }

  /// Writes, changes or removes the one strap alarm this reminder owns. A
  /// slot is ours only while it still reads as it was written. An alarm the
  /// strap could not take now stays pending: the next pass tries again.
  Future<void> _syncStrap(WindDownSchedule? schedule) async {
    final applied = _settings.strapAlarm.value;
    final mask = schedule?.repeatMask;
    if (schedule == null && applied == null) return;
    if (schedule != null &&
        applied != null &&
        applied.sameSchedule(schedule.hour, schedule.minute, mask!)) {
      return;
    }
    try {
      final read = await _alarms.read();
      final mine = applied == null
          ? null
          : read.alarms.firstWhereOrNull(
              (alarm) =>
                  alarm.index == applied.index &&
                  applied.sameSchedule(
                    alarm.hour,
                    alarm.minute,
                    alarm.repeatMask,
                  ),
            );
      if (schedule == null) {
        if (mine != null) await _alarms.delete(mine.index);
        await _settings.setStrapAlarm(null);
        _log('• strap reminder alarm removed');
        return;
      }
      final int index;
      if (mine != null) {
        await _alarms.edit(
          mine.index,
          hour: schedule.hour,
          minute: schedule.minute,
          repeatMask: mask!,
          enabled: true,
        );
        index = mine.index;
      } else {
        final added = await _alarms.add(
          StrapAlarmDraft(
            hour: schedule.hour,
            minute: schedule.minute,
            repeatMask: mask!,
          ),
        );
        index = added.index;
      }
      await _settings.setStrapAlarm(
        WindDownStrapAlarm(
          index: index,
          hour: schedule.hour,
          minute: schedule.minute,
          repeatMask: mask,
        ),
      );
      _log('• strap reminder alarm in slot $index');
    } on StrapAlarmException catch (error) {
      _log('✗ strap reminder alarm pending: $error');
    }
  }
}
