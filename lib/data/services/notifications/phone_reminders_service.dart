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

/// Keeps the old-sync and check-in reminders in line with the last full sync,
/// the check-in and the sleep plan's night.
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
    List<Stream<Object?>> changes = const [],
    DateTime Function()? now,
  }) : _reminders = reminders,
       _store = store,
       _clocks = clocks,
       _pending = pending,
       _checkIns = checkIns,
       _sleep = sleep,
       _changes = changes,
       _now = now ?? DateTime.now;

  static const Duration oldSyncAfter = Duration(hours: 24);

  /// Room to answer on Today, right after the sync, before the phone asks.
  static const Duration checkInDelay = Duration(minutes: 30);

  static const String answeredDayKey = 'reminder_check_in_answered';

  final ReminderScheduler _reminders;
  final SettingsStore _store;
  final SyncClocksStorage _clocks;
  final CheckInPendingStorage _pending;
  final CheckInsService _checkIns;
  final SleepService _sleep;
  final List<Stream<Object?>> _changes;
  final DateTime Function() _now;
  final List<StreamSubscription<Object?>> _subs = [];
  Future<void> _tail = Future<void>.value();

  Future<void> start() {
    for (final change in _changes) {
      _subs.add(change.listen((_) => unawaited(sync())));
    }
    _subs.add(_pending.saved.listen((day) => unawaited(_answered(day))));
    return sync();
  }

  @override
  void onClose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    super.onClose();
  }

  /// Forget: the sync clock is gone, so what waited on it goes too.
  Future<void> forgetStrap() => _serial(() async {
    await _reminders.clear(Reminder.oldSync);
    await _reminders.clear(Reminder.checkIn);
  });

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

  Future<void> _checkIn() async {
    final now = _now();
    final day = todayDayKey(now: now);
    final last = _clocks.lastSyncDone;
    final synced = last == null ? null : istWallClock(last);
    if (synced == null ||
        dayKeyFor(synced) != day ||
        synced.hour * 60 + synced.minute < wakingStartMin ||
        _store.getString(answeredDayKey) == day ||
        (await _pending.read()).containsKey(day)) {
      return _reminders.clear(Reminder.checkIn);
    }
    final closes = dayKeyToDate(day).add(
      const Duration(minutes: wakingEndMin, seconds: -istOffsetSec),
    );
    if (now.isBefore(closes)) {
      try {
        if ((await _checkIns.fetchDay(day)).isScored) return await _recordAnswer(day);
      } on ApiException catch (error) {
        if (error.isUnservedRoute) return _reminders.clear(Reminder.checkIn);
        _log('check-in read failed', error);
      } catch (error) {
        _log('check-in read failed', error);
      }
    }
    await _reminders.raise(
      Reminder.checkIn,
      episode: day,
      from: last!.add(checkInDelay),
      notAfter: closes,
    );
  }

  Future<void> _answered(String day) => _serial(() async {
    if (day == todayDayKey(now: _now())) await _recordAnswer(day);
  });

  Future<void> _recordAnswer(String day) async {
    await _store.set(answeredDayKey, day);
    await _reminders.clear(Reminder.checkIn);
  }

  Future<void> _serial(Future<void> Function() job) => _tail = _tail
      .then((_) => job())
      .catchError((Object error) => _log('reminder pass failed', error));

  static void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: 'reminders', error: error);
}
