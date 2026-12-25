import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/storage/battery_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/battery/low_battery_notifier.dart';

/// What one battery reading did to the low-battery episode.
enum BatteryReminderOutcome {
  /// The level was outside 0-100, or the reading was stale.
  ignored,

  /// Low with no charge state: nothing is decided.
  unknown,

  /// Above the threshold: the episode is armed again.
  rearmed,

  /// Low and charging: no reminder, and no recovery is assumed.
  suppressed,

  /// Low, not charging, and this episode already sent or was suppressed.
  statusOnly,

  /// The reminder is switched off, so nothing was committed.
  off,

  /// A reminder is committed but notifications are denied; nothing is sent.
  denied,

  /// The notification could not be posted; the reminder stays pending.
  failed,

  /// The reminder was posted and recorded.
  posted,
}

/// The 15 percent battery reminder setting and its last send.
///
/// No reminder setting or delivery record exists yet, so the values come from
/// the `strap-battery-reminder` capability fixture in debug builds and tests,
/// and nowhere else. A write keeps the value in memory for this session only.
class StrapBatteryReminderService extends ApiService {
  StrapBatteryReminderService(
    super.server, {
    super.dio,
    super.policy,
    this.episodes,
    this.notifier,
    this.permission = const PlatformNotificationPermission(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const String capability = 'strap-battery-reminder';

  /// A reminder fires at or below this percent.
  static const int threshold = 15;

  /// A reading older than this creates or re-arms nothing.
  static const Duration staleAfter = Duration(minutes: 10);

  final BatteryReminderStorage? episodes;
  final LowBatteryNotifier? notifier;
  final NotificationPermission permission;
  final DateTime Function() _now;
  final Map<String, Future<void>> _tails = {};

  final Rxn<StrapBatteryReminder> _reminder = Rxn<StrapBatteryReminder>();

  /// The last value read or written; null before the first read.
  Rxn<StrapBatteryReminder> get reminder => _reminder;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapBatteryReminder> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(
      capability,
      () => StrapBatteryReminder.fromJson(data),
    );
    _reminder.value = found;
    return found;
  }

  /// Turns the reminder on or off. The sample only changes this session's
  /// value; a failure keeps the old one.
  Future<StrapBatteryReminder> setEnabled(bool enabled) async {
    final current = _reminder.value;
    if (current == null) {
      final data = await capabilityFixture(capability);
      return _store(
        StrapBatteryReminder.fromJson({...data, 'enabled': enabled}),
      );
    }
    return _store(
      StrapBatteryReminder(enabled: enabled, sentAt: current.sentAt),
    );
  }

  /// Moves the last send to [at], which hides the reminder for a while.
  Future<StrapBatteryReminder> setSnoozed({required DateTime at}) async {
    final current = _reminder.value;
    return _store(StrapBatteryReminder(enabled: current?.enabled, sentAt: at));
  }

  StrapBatteryReminder _store(StrapBatteryReminder value) {
    _reminder.value = value;
    return value;
  }

  /// Applies one fresh reading for [strapId]. [charging] is null when the
  /// strap did not say. Readings for one strap run one at a time.
  Future<BatteryReminderOutcome> observe(
    String strapId, {
    required int level,
    required bool? charging,
    required DateTime observedAt,
  }) => _serial(
    strapId,
    () => _apply(strapId, level, charging, observedAt.toUtc()),
  );

  /// Runs the stored latest reading again, for when notifications come back:
  /// the current reading decides, not the one that was blocked.
  Future<BatteryReminderOutcome> reevaluate(String strapId) async {
    final last = episodes?.read(strapId);
    if (last == null) return BatteryReminderOutcome.ignored;
    return observe(
      strapId,
      level: last.lastLevel,
      charging: last.lastCharging,
      observedAt: last.observedAt,
    );
  }

  /// Drops this strap's episode, for Forget.
  Future<void> clearFor(String strapId) => _serial(strapId, () async {
    final episode = episodes?.read(strapId);
    if (episode != null && episode.phase != BatteryEpisodePhase.armed) {
      await _cancel(strapId, episode.number);
    }
    await episodes?.clearFor(strapId);
  });

  /// The notification id of [number] for [strapId]; the same after a restart.
  static int notificationId(String strapId, int number) {
    var hash = 0x811c9dc5;
    for (final unit in strapId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return ((hash & 0x7FFFF) << 8) | (number & 0xFF);
  }

  Future<T> _serial<T>(String strapId, Future<T> Function() run) {
    final done = Completer<T>();
    final previous = _tails[strapId] ?? Future<void>.value();
    final tail = previous.then((_) async {
      try {
        done.complete(await run());
      } catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    _tails[strapId] = tail;
    return done.future;
  }

  Future<BatteryReminderOutcome> _apply(
    String strapId,
    int level,
    bool? charging,
    DateTime observedAt,
  ) async {
    final storage = episodes;
    if (storage == null || level < 0 || level > 100) {
      _log('ignored level=$level');
      return BatteryReminderOutcome.ignored;
    }
    if (_now().difference(observedAt) > staleAfter) {
      _log('ignored stale reading level=$level');
      return BatteryReminderOutcome.ignored;
    }
    final current = storage.read(strapId);
    BatteryEpisode next(int number, BatteryEpisodePhase phase) =>
        BatteryEpisode(
          number: number,
          phase: phase,
          lastLevel: level,
          lastCharging: charging,
          observedAt: observedAt,
        );

    if (level > threshold) {
      if (current != null && current.phase != BatteryEpisodePhase.armed) {
        await _cancel(strapId, current.number);
      }
      await storage.write(
        strapId,
        next(current?.number ?? 0, BatteryEpisodePhase.armed),
      );
      _log('rearmed level=$level');
      return BatteryReminderOutcome.rearmed;
    }
    if (charging == null) {
      _log('low level=$level, charge state unknown');
      return BatteryReminderOutcome.unknown;
    }
    final base = current ?? next(0, BatteryEpisodePhase.armed);
    if (charging) {
      if (current != null && current.phase != BatteryEpisodePhase.armed) {
        await _cancel(strapId, current.number);
      }
      final phase = base.phase == BatteryEpisodePhase.armed
          ? BatteryEpisodePhase.issued
          : base.phase;
      await storage.write(strapId, next(base.number, phase));
      _log('suppressed level=$level charging');
      return BatteryReminderOutcome.suppressed;
    }
    if (base.phase == BatteryEpisodePhase.issued) {
      await storage.write(strapId, next(base.number, base.phase));
      return BatteryReminderOutcome.statusOnly;
    }
    if (_reminder.value?.enabled == false) {
      _log('low level=$level, reminder is off');
      return BatteryReminderOutcome.off;
    }
    final number = base.phase == BatteryEpisodePhase.armed
        ? base.number + 1
        : base.number;
    await storage.write(strapId, next(number, BatteryEpisodePhase.pending));
    if (!await permission.isGranted()) {
      _log('pending #$number level=$level, notifications denied');
      return BatteryReminderOutcome.denied;
    }
    final id = notificationId(strapId, number);
    try {
      await notifier?.post(id: id, level: level);
    } catch (error) {
      AppLogger.instance.log(
        'Low battery post failed id=$id',
        tag: _tag,
        error: error,
      );
      return BatteryReminderOutcome.failed;
    }
    await storage.write(strapId, next(number, BatteryEpisodePhase.issued));
    _log('posted #$number id=$id level=$level');
    return BatteryReminderOutcome.posted;
  }

  Future<void> _cancel(String strapId, int number) async {
    final id = notificationId(strapId, number);
    try {
      await notifier?.cancel(id);
      _log('retired id=$id');
    } catch (error) {
      AppLogger.instance.log(
        'Low battery cancel failed id=$id',
        tag: _tag,
        error: error,
      );
    }
  }

  static const String _tag = 'battery';

  void _log(String message) =>
      AppLogger.instance.log('Low battery $message', tag: _tag);
}
