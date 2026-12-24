import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/strap_label.dart';
import 'package:heliolytics/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/data/models/battery_history.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';

/// The Battery page states OpenPencil draws.
enum StrapBatteryPageState {
  loading,
  historyFailed,
  offline,
  strapAway,
  unknown,
  charging,
  critical5,
  low15,
  drainingFast,
  loaded,
}

/// The hand-written footer line, as a token the view turns into copy.
enum BatteryFooterNote {
  readingStrap,
  chargeNow,
  chargeTonight,
  lastsAllWeek,
  thirstyStrap,
  toppingUp,
  tryAgain,
  offline,
  outOfRange,
  notReadYet,
  none,
}

/// Strap › Battery: the live level and charging from the strap link, the
/// 14-day history from the server, and the estimates both give.
///
/// Rules from `notes/strap-setup-you.md`: `daysLeft = floor(level / drain)`,
/// null when `drain` is 0. The footer asks to charge now at 5 or less, tonight
/// between 6 and 15, and says it lasts all week above 15 when at least a week
/// is left. Draining fast is when the last completed day's drop is at least
/// twice the median of the other drops.
class StrapBatteryController extends GetxController {
  StrapBatteryController({
    required BandSessionService band,
    required BatteryHistoryService history,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    required StrapHealthConfigService health,
    StrapBatteryReminderService? reminder,
    DateTime Function()? now,
  }) : _band = band,
       _history = history,
       _auth = auth,
       _connectivity = connectivity,
       _health = health,
       _reminder = reminder,
       _now = now ?? DateTime.now {
    _subscriptions.add(_band.snapshot.listen((_) => update()));
    _subscriptions.add(
      _band.batteryStatus.listen((live) {
        level.value = live?.level;
        charging.value = live?.isCharging ?? false;
        update();
      }),
    );
    _loading = load();
  }

  final BandSessionService _band;
  final BatteryHistoryService _history;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final StrapHealthConfigService _health;
  final StrapBatteryReminderService? _reminder;
  final DateTime Function() _now;

  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Days of history the page draws.
  static const int windowDays = 14;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final RxnInt level = RxnInt();
  final RxnInt savedLevel = RxnInt();
  final RxBool charging = false.obs;
  final Rxn<BatteryHistory> history = Rxn<BatteryHistory>();
  final RxBool historyFailed = false.obs;
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();
  final Rx<String> strapLabel = Rx<String>('');

  /// The hero caption, e.g. `HELIO ..A3F2`.
  String get heroLabel => strapLabel.value;
  final Rxn<StrapBatteryReminder> reminder = Rxn<StrapBatteryReminder>();

  Future<void>? _loading;
  Future<void>? _inFlight;
  Future<void>? _toggleInFlight;
  Future<void>? _reminderInFlight;
  Future<void>? _connectInFlight;
  int _generation = 0;

  /// True while the history retry runs.
  final RxBool retrying = false.obs;

  /// True while a connect from a banner runs.
  final RxBool connecting = false.obs;

  /// Why the last connect from a banner failed.
  final RxnString connectError = RxnString();

  /// True after the last Snooze could not be saved.
  final RxBool snoozeFailed = false.obs;

  /// Completes when the first [load] finishes; tests use it.
  Future<void> get loaded => _loading ?? Future<void>.value();

  /// The live level when the strap link has it, else the saved one.
  int? get shownLevel => level.value ?? savedLevel.value;

  bool get strapConnected => _band.snapshot.value.isConnected;

  bool get offline => _connectivity.offline.value;

  /// Percent lost per day over the window.
  int? get drainPerDay {
    final value = history.value?.drainPerDayPct;
    return value?.round();
  }

  /// Whole days left at the current level; null when unknown or no drain.
  int? get daysLeft {
    final level = shownLevel;
    final drain = drainPerDay;
    if (level == null || drain == null || drain <= 0) return null;
    return level ~/ drain;
  }

  /// Every completed day's drop, oldest first; days with a charge skipped.
  List<int> get dayDrops {
    final points = history.value?.points ?? const <BatteryHistoryPoint>[];
    final byDay = <String, BatteryHistoryPoint>{};
    for (final point in points) {
      final wall = istWallClock(point.at);
      if (wall.hour != 18) continue;
      byDay[dayKeyFor(wall)] = point;
    }
    final days = byDay.keys.toList()..sort();
    final drops = <int>[];
    for (var index = 1; index < days.length; index++) {
      final previous = byDay[days[index - 1]]!;
      final current = byDay[days[index]]!;
      if (_chargedBetween(previous, current)) continue;
      drops.add(previous.level - current.level);
    }
    return drops;
  }

  /// The usual daily drop, the median of every drop but the newest.
  int? get usualDrain {
    final drops = dayDrops;
    if (drops.length < 2) return null;
    return _median(drops.sublist(0, drops.length - 1));
  }

  /// The newest completed day's drop.
  int? get nowDrain => dayDrops.isEmpty ? null : dayDrops.last;

  /// Now against usual, one decimal; null when usual is zero or unknown.
  double? get drainRatio {
    final usual = usualDrain;
    final now = nowDrain;
    if (usual == null || now == null || usual <= 0) return null;
    return now / usual;
  }

  bool get drainingFast {
    final usual = usualDrain;
    final now = nowDrain;
    if (usual == null || now == null || usual <= 0) return false;
    return now >= 2 * usual;
  }

  /// The 15 percent reminder threshold OpenPencil draws.
  static const int reminderLevel = 15;

  /// Whether the 15 percent reminder is on; null before it is read.
  bool? get reminderEnabled => reminder.value?.enabled;

  /// `Sent just now`, or the last send as `Sent 12m ago`; null when it never
  /// sent.
  String? get reminderSentLabel {
    final sentAt = reminder.value?.sentAt;
    if (sentAt == null) return null;
    final ago = _now().difference(sentAt);
    final minutes = ago.inMinutes;
    if (minutes < 1) return 'Sent just now';
    if (minutes < 60) return 'Sent ${minutes}m ago';
    final hours = ago.inHours;
    if (hours < 24) return 'Sent ${hours}h ago';
    return 'Sent ${ago.inDays}d ago';
  }

  /// The last live strap status, for the charging card and hero chip.
  StrapBatteryStatus? get liveStatus => _band.batteryStatus.value;

  /// Minutes to a full charge, as the strap reported it.
  int? get chargeMinutes => _band.batteryStatus.value?.chargeTimeMinutes;

  /// When charging started, from the latest charging reading in history.
  DateTime? get chargingSince {
    final points = history.value?.points ?? const <BatteryHistoryPoint>[];
    DateTime? latest;
    for (final point in points) {
      if ((point.chargeState ?? 0) == 0) continue;
      if (latest == null || point.at.isAfter(latest)) latest = point.at;
    }
    return latest;
  }

  /// How long ago the level was last read, from the saved sync time.
  Duration? get lastSyncAgo {
    final at = lastSyncAt.value;
    if (at == null) return null;
    return _now().difference(at);
  }

  /// How long ago the level was read, for the strap-away chip.
  Duration? get lastReadAgo => lastSyncAgo;

  /// The injected clock, for the view's day grid.
  DateTime get nowForView => _now();

  /// Whether the low-battery banner was closed by Dismiss or Snooze.
  final RxBool bannerDismissed = false.obs;

  void dismissBanner() => bannerDismissed.value = true;

  /// The app's all-day SpO2 choice, falling back to the strap's report.
  bool get allDayChoice {
    final state = _health.state.value;
    return state.desired.allDay ?? state.config?.spo2AllDay ?? false;
  }

  /// True while the strap's health settings are read or written.
  bool get allDaySaving => _health.state.value.isBusy;

  /// The state OpenPencil draws. The first match wins:
  /// 1. the first load is running,
  /// 2. the phone is offline,
  /// 3. the strap link is not connected,
  /// 4. no level was ever read,
  /// 5. the history read failed,
  /// 6. the strap is charging,
  /// 7. 5 percent or less,
  /// 8. 15 percent or less,
  /// 9. the last day drained twice the usual,
  /// 10. everything else.
  StrapBatteryPageState get state {
    if (status.value == LoadStatus.loading) {
      return StrapBatteryPageState.loading;
    }
    if (offline) return StrapBatteryPageState.offline;
    if (!strapConnected) return StrapBatteryPageState.strapAway;
    final level = shownLevel;
    if (level == null) return StrapBatteryPageState.unknown;
    if (historyFailed.value) return StrapBatteryPageState.historyFailed;
    if (charging.value) return StrapBatteryPageState.charging;
    if (level <= 5) return StrapBatteryPageState.critical5;
    if (level <= 15) return StrapBatteryPageState.low15;
    if (drainingFast) return StrapBatteryPageState.drainingFast;
    return StrapBatteryPageState.loaded;
  }

  /// The footer line for [state].
  BatteryFooterNote get footerNote => switch (state) {
    StrapBatteryPageState.loading => BatteryFooterNote.readingStrap,
    StrapBatteryPageState.offline => BatteryFooterNote.offline,
    StrapBatteryPageState.strapAway => BatteryFooterNote.outOfRange,
    StrapBatteryPageState.unknown => BatteryFooterNote.notReadYet,
    StrapBatteryPageState.historyFailed => BatteryFooterNote.tryAgain,
    StrapBatteryPageState.charging => BatteryFooterNote.toppingUp,
    StrapBatteryPageState.drainingFast => BatteryFooterNote.thirstyStrap,
    StrapBatteryPageState.critical5 => BatteryFooterNote.chargeNow,
    StrapBatteryPageState.low15 => BatteryFooterNote.chargeTonight,
    StrapBatteryPageState.loaded =>
      (daysLeft ?? 0) >= 7
          ? BatteryFooterNote.lastsAllWeek
          : BatteryFooterNote.none,
  };

  /// Reads the saved level, the live strap level and the 14-day history. A
  /// reply from an older load never replaces a newer one.
  Future<void> load() {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    return _load(generation);
  }

  Future<void> _load(int generation) async {
    final levelRead = _readLevel();
    final historyRead = _readHistory(generation);
    final reminderRead = _readReminder();
    await Future.wait([levelRead, historyRead, reminderRead]);
    if (generation != _generation) return;
    status.value = LoadStatus.ready;
    update();
  }

  Future<void> _readLevel() async {
    try {
      savedLevel.value = await _auth.readBattery();
      lastSyncAt.value = await _auth.readLastFetchAt();
    } catch (_) {
      savedLevel.value = null;
    }
    try {
      final name = await _auth.readName();
      final mac = await _auth.readMac();
      strapLabel.value = buildStrapLabel(name, mac);
    } catch (_) {
      // The hero caption is best-effort; the level above still counts.
    }
    final live = _band.batteryStatus.value;
    level.value = live?.level;
    charging.value = live?.isCharging ?? false;
  }

  Future<void> _readHistory(int generation) async {
    final to = todayDayKey(now: _now());
    final from = shiftDayKey(to, -(windowDays - 1));
    try {
      final read = await _history.fetch(from: from, to: to);
      if (generation != _generation) return;
      history.value = read;
      historyFailed.value = false;
    } catch (_) {
      if (generation != _generation) return;
      historyFailed.value = true;
    }
  }

  Future<void> _readReminder() async {
    final service = _reminder;
    if (service == null) return;
    try {
      reminder.value = await service.fetch();
    } catch (_) {
      reminder.value = null;
    }
  }

  /// Turns the 15 percent reminder on or off. A second tap while one write is
  /// open returns the open one; a failure keeps the old value.
  Future<void> setReminder(bool on) {
    final service = _reminder;
    if (service == null) return Future<void>.value();
    final open = _reminderInFlight;
    if (open != null) return open;
    final previous = reminder.value;
    final call = service
        .setEnabled(on)
        .then((value) {
          reminder.value = value;
        })
        .catchError((Object _) {
          reminder.value = previous;
        })
        .whenComplete(() => _reminderInFlight = null);
    _reminderInFlight = call;
    return call;
  }

  /// Records that the user tapped Snooze; no duration is attached.
  /// When the user last tapped Snooze; null when they never did.
  DateTime? get snoozedAt => reminder.value?.snoozedAt;

  Future<void> snoozeReminder() {
    final service = _reminder;
    final current = reminder.value;
    if (service == null || current == null) return Future<void>.value();
    final open = _reminderInFlight;
    if (open != null) return open;
    snoozeFailed.value = false;
    final call = service
        .setSnoozed(at: _now())
        .then((value) {
          reminder.value = value;
          bannerDismissed.value = true;
        })
        .catchError((Object _) {
          reminder.value = current;
          snoozeFailed.value = true;
        })
        .whenComplete(() => _reminderInFlight = null);
    _reminderInFlight = call;
    return call;
  }

  /// Retries the history read. Another call while one is open returns the
  /// open one.
  Future<void> retryHistory() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    retrying.value = true;
    final call = _readHistory(generation).whenComplete(() {
      retrying.value = false;
      if (generation != _generation) return;
      _inFlight = null;
      status.value = LoadStatus.ready;
      update();
    });
    _inFlight = call;
    return call;
  }

  /// Connects to the strap, which reports its battery, then reads the level.
  /// Another call while one is open returns the open one; a failure sets
  /// [connectError].
  Future<void> readStrap() {
    final open = _connectInFlight;
    if (open != null) return open;
    final call = _connect().whenComplete(() => _connectInFlight = null);
    _connectInFlight = call;
    return call;
  }

  Future<void> _connect() async {
    connecting.value = true;
    connectError.value = null;
    try {
      final failure = await _band.connectStrap();
      connectError.value = failure?.message;
      if (failure == null) await _readLevel();
    } catch (error) {
      AppLogger.instance.log(
        'Battery connect failed',
        tag: 'strap-battery',
        error: error,
      );
      connectError.value = bandFailureMessage(BandFailure.unreachable);
    } finally {
      connecting.value = false;
      update();
    }
  }

  /// Saves and applies the all-day SpO2 choice. Another tap while one is
  /// open returns the open write.
  Future<void> setAllDay(bool on) {
    final open = _toggleInFlight;
    if (open != null) return open;
    final call = _health
        .setAllDay(on)
        .whenComplete(() => _toggleInFlight = null);
    _toggleInFlight = call;
    return call;
  }

  static bool _chargedBetween(
    BatteryHistoryPoint previous,
    BatteryHistoryPoint current,
  ) =>
      (previous.chargeState ?? 0) != 0 ||
      (current.chargeState ?? 0) != 0 ||
      current.level > previous.level;

  static int _median(List<int> values) {
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle];
    return ((sorted[middle - 1] + sorted[middle]) / 2).round();
  }

  @override
  void onClose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.onClose();
  }
}
