import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/notifications/night_window.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/notifications/reminder_scheduler.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';

/// Keeps the old-sync reminder in line with the last full sync, and the
/// check-in reminder with the check-in and the sleep plan's wake time.
///
/// Both are scheduled ahead with the phone, so they come with the app closed;
/// each pass moves or cancels them.
class PhoneRemindersService extends GetxService {
  PhoneRemindersService({
    required ReminderScheduler reminders,
    required SettingsStore store,
    required SyncClocksStorage clocks,
    required CheckInPendingStorage pending,
    required CheckInsService checkIns,
    required SleepService sleep,
    required bool Function() onboarded,
    List<Stream<Object?>> changes = const [],
    DateTime Function()? now,
  }) : _reminders = reminders,
       _store = store,
       _clocks = clocks,
       _pending = pending,
       _checkIns = checkIns,
       _sleep = sleep,
       _onboarded = onboarded,
       _changes = changes,
       _now = now ?? DateTime.now;

  static const Duration oldSyncAfter = Duration(hours: 24);

  static const Duration checkInAfterWake = Duration(hours: 1);

  /// The check-in time on a day the plan is not on.
  static const int checkInDefaultMin = 9 * 60;

  static const String answeredDayKey = 'reminder_check_in_answered';

  final ReminderScheduler _reminders;
  final SettingsStore _store;
  final SyncClocksStorage _clocks;
  final CheckInPendingStorage _pending;
  final CheckInsService _checkIns;
  final SleepService _sleep;
  final bool Function() _onboarded;
  final List<Stream<Object?>> _changes;
  final DateTime Function() _now;
  final List<StreamSubscription<Object?>> _subs = [];
  Future<void> _tail = Future<void>.value();

  Future<void> start() async {
    await _reminders.createChannels();
    for (final change in _changes) {
      _subs.add(change.listen((_) => unawaited(sync())));
    }
    _subs.add(_pending.saved.listen((day) => unawaited(_answered(day))));
    await sync();
  }

  @override
  void onClose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    super.onClose();
  }

  /// Forget: the sync clock is gone, so what waited on it goes too.
  Future<void> forgetStrap() =>
      _serial(() => _reminders.clear(Reminder.oldSync));

  Future<void> sync() => _serial(() async {
    try {
      await _reminders.saveNight(
        NightWindow.fromPlan(await _sleep.fetchPlan()),
      );
    } catch (error) {
      _log('plan read failed, the last night window stays', error);
    }
    await _oldSync();
    await _checkIn();
    await _reminders.refresh(Reminder.strapOff);
  });

  Future<void> _oldSync() async {
    final last = _clocks.lastSyncDone;
    if (last == null) return _reminders.clear(Reminder.oldSync);
    await _reminders.raise(
      Reminder.oldSync,
      episode: last.toIso8601String(),
      from: last.add(oldSyncAfter),
    );
  }

  /// Holds one check-in reminder: today's while it is still to come or already
  /// out, else the next day's. Nothing further ahead, so an app that is never
  /// opened asks once.
  Future<void> _checkIn() async {
    if (!_onboarded()) return _reminders.clear(Reminder.checkIn);
    final now = _now();
    var day = todayDayKey(now: now);
    var at = _checkInAt(day);
    var asksToday =
        at != null &&
        (at.isAfter(now) || _reminders.episodeOf(Reminder.checkIn) == day) &&
        now.isBefore(_istInstant(day, wakingEndMin));
    if (asksToday) {
      final answered = await _isAnswered(day);
      if (answered == null) return _reminders.clear(Reminder.checkIn);
      asksToday = !answered;
    }
    if (!asksToday) {
      at = null;
      for (var ahead = 0; at == null && ahead < 7; ahead++) {
        day = shiftDayKey(day, 1);
        at = _checkInAt(day);
      }
    }
    if (at == null) return _reminders.clear(Reminder.checkIn);
    await _reminders.raise(Reminder.checkIn, episode: day, from: at);
  }

  /// When [day]'s check-in is asked for; null when the card has closed by then.
  DateTime? _checkInAt(String day) {
    final wake = _reminders.night.wakeMinFor(dayKeyToDate(day));
    final minute = wake == null
        ? checkInDefaultMin
        : wake + checkInAfterWake.inMinutes;
    return minute < wakingEndMin ? _istInstant(day, minute) : null;
  }

  static DateTime _istInstant(String day, int minute) =>
      dayKeyToDate(day).add(Duration(minutes: minute, seconds: -istOffsetSec));

  /// Null when the server has no check-ins to answer.
  Future<bool?> _isAnswered(String day) async {
    if (_store.getString(answeredDayKey) == day ||
        (await _pending.read()).containsKey(day)) {
      return true;
    }
    try {
      if (!(await _checkIns.fetchDay(day)).isScored) return false;
      await _store.set(answeredDayKey, day);
      return true;
    } on ApiException catch (error) {
      if (error.isUnservedRoute) return null;
      _log('check-in read failed', error);
    } catch (error) {
      _log('check-in read failed', error);
    }
    return false;
  }

  Future<void> _answered(String day) => _serial(() async {
    if (day != todayDayKey(now: _now())) return;
    await _store.set(answeredDayKey, day);
    await _checkIn();
  });

  Future<void> _serial(Future<void> Function() job) => _tail = _tail
      .then((_) => job())
      .catchError((Object error) => _log('reminder pass failed', error));

  static void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: 'reminders', error: error);
}
