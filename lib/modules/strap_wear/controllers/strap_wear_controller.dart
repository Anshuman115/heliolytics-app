import 'dart:async';

import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/strap_label.dart';
import 'package:heliolytics/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';

/// The Wear page states OpenPencil draws.
enum StrapWearPageState {
  loading,
  historyFailed,
  noData,
  offline,
  noPermission,
  strapAway,
  charging,
  offWrist,
  partDay,
  onWrist,
}

/// The hand-written footer line, as a token the view turns into copy.
enum WearFooterNote {
  readingWrist,
  tryAgain,
  offline,
  putItOn,
  gapsHurtScores,
  outOfRange,
  seeYouSoon,
  none,
}

/// One hour of today on the wear strip: worn, off, charging, a gap with no
/// wear evidence, or not yet known.
enum WearHourKind { worn, off, charging, gap, upcoming, accent }

/// How a past day reads on the week dots.
enum WearDayKind { good, fair, low, empty }

/// Strap › Wear: today's wear segments from the server route, the off-body
/// reminder setting and the live strap link state. The strap reports no
/// contact quality (owner decision 2026-12-16), so the page shows none.
///
/// A part day is today's worn time below the scoring floor the server sends
/// as `thresholdMin`, flagged by its `partial`.
class StrapWearController extends GetxController {
  StrapWearController({
    required BandSessionService band,
    required WearSegmentsService wear,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    required StrapOffBodyService offBody,
    required NotificationPermission permission,
    FindDeviceService? find,
    DateTime Function()? now,
    Future<bool> Function()? notificationsBlocked,
    Future<void> Function()? openSettings,
  }) : _band = band,
       _blocked =
           notificationsBlocked ??
           (() async =>
               !await Permission.notification.shouldShowRequestRationale),
       _openSettings = openSettings ?? openAppSettings,
       _wear = wear,
       _auth = auth,
       _connectivity = connectivity,
       _offBody = offBody,
       _permission = permission,
       _find = find,
       _now = now ?? DateTime.now {
    _subscriptions.add(_band.snapshot.listen((_) => update()));
    _subscriptions.add(_band.batteryStatus.listen((_) => update()));
    _loading = load();
  }

  final BandSessionService _band;
  final WearSegmentsService _wear;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final StrapOffBodyService _offBody;
  final NotificationPermission _permission;
  final FindDeviceService? _find;
  final DateTime Function() _now;

  /// After a refused request, true when Android will not ask again.
  final Future<bool> Function() _blocked;
  final Future<void> Function() _openSettings;

  /// True while a retry of today's read runs.
  final RxBool retrying = false.obs;

  /// True while a connect from the banner runs.
  final RxBool connecting = false.obs;

  /// Why the last connect from the banner failed.
  final RxnString connectError = RxnString();

  /// True while the reminder switch is being written.
  final RxBool reminderSaving = false.obs;

  /// Why the last reminder write failed.
  final Rxn<Object> reminderError = Rxn<Object>();

  /// Whether the Find buzz runs.
  bool get finding => _find?.finding.value ?? false;

  /// Why the last Find command failed.
  FindDeviceFailure? get findFailure => _find?.failure.value;

  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// The scoring floor in minutes when the server sent none (10 h).
  static const int defaultScoringFloorMin = 600;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<WearSegmentsDay> today = Rxn<WearSegmentsDay>();
  final Rxn<WearSegmentsDay> savedToday = Rxn<WearSegmentsDay>();
  final Map<String, WearSegmentsDay> week = <String, WearSegmentsDay>{};
  final Map<String, WearSegmentsDay> savedWeek = <String, WearSegmentsDay>{};
  final RxBool historyFailed = false.obs;
  final Rxn<StrapOffBodyReminder> reminder = Rxn<StrapOffBodyReminder>();
  final RxBool notificationsGranted = true.obs;
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();
  final Rx<String> strapLabel = Rx<String>('');

  /// Whether the part-day banner shows why instead of the scoring floor.
  final RxBool whyOpen = false.obs;

  /// The hero caption, e.g. `HELIO ..A3F2`.
  String get heroLabel => strapLabel.value;

  Future<void>? _loading;
  Future<void>? _inFlight;
  Future<void>? _permissionInFlight;
  Future<void>? _toggleInFlight;
  int _generation = 0;

  /// Completes when the first [load] finishes; tests use it.
  Future<void> get loaded => _loading ?? Future<void>.value();

  bool get strapConnected => _band.snapshot.value.isConnected;

  bool get offline => _connectivity.offline.value;

  bool get charging => _band.batteryStatus.value?.isCharging ?? false;

  /// How long ago the wear data was saved, from the saved sync time.
  Duration? get savedAgo {
    final at = lastSyncAt.value;
    if (at == null) return null;
    return _now().difference(at);
  }

  /// The injected clock, for the view's day grid.
  DateTime get nowForView => _now();

  /// When the strap last reported worn, on the away frame.
  DateTime? get lastSeenAt => lastSyncAt.value;

  WearSegmentsDay? get _shownDay => offline ? savedToday.value : today.value;

  /// Worn minutes today, from the saved copy when offline; null when the day
  /// has no usable minute or is not read yet.
  int? get shownWornMin => _shownDay?.wornMin;

  /// The scoring floor for today; the server threshold, else 10 h.
  int get scoringFloorMin =>
      (today.value ?? savedToday.value)?.thresholdMin ?? defaultScoringFloorMin;

  /// True when today has worn minutes and the server flags the day partial.
  bool get partDay {
    final day = _shownDay;
    return day != null && day.wornMin != null && day.partial;
  }

  /// True when today was read and has no usable minute (`wornMin` is null).
  /// This is never zero worn time and never a part day.
  bool get noData {
    final day = _shownDay;
    return day != null && day.wornMin == null;
  }

  /// Shows or hides the part-day evidence on the banner.
  void togglePartDayWhy() => whyOpen.toggle();

  /// Minutes today in segments of [state], from the shown day.
  int _minutesIn(String state) {
    var total = 0;
    for (final segment in _shownDay?.segments ?? const <WearSegment>[]) {
      if (segment.state == state) {
        total += _minutesBetween(segment.start, segment.end);
      }
    }
    return total;
  }

  /// Off-wrist minutes across today's segments.
  int get offTodayMin => _minutesIn('off');

  /// Charging minutes across today's segments.
  int get chargingTodayMin => _minutesIn('charging');

  /// Minutes from midnight to the latest segment end that no segment covers:
  /// no wear evidence, neither off nor worn.
  int get gapTodayMin {
    final segments = _shownDay?.segments ?? const <WearSegment>[];
    var covered = 0;
    var end = 0;
    for (final segment in segments) {
      covered += _minutesBetween(segment.start, segment.end);
      final to = _toMinutes(segment.end);
      if (to > end) end = to;
    }
    return end > covered ? end - covered : 0;
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. the first load is running,
  /// 2. the phone is offline with a saved copy,
  /// 3. notifications are off,
  /// 4. the history read failed,
  /// 5. today has no usable minute (no data),
  /// 6. the strap link is not connected,
  /// 7. the strap is charging,
  /// 8. the latest segment is off wrist,
  /// 9. today is a part day,
  /// 10. everything else.
  StrapWearPageState get state {
    if (status.value == LoadStatus.loading) {
      return StrapWearPageState.loading;
    }
    if (offline && (savedToday.value != null || savedWeek.isNotEmpty)) {
      return StrapWearPageState.offline;
    }
    if (!notificationsGranted.value) {
      return StrapWearPageState.noPermission;
    }
    if (historyFailed.value) return StrapWearPageState.historyFailed;
    if (noData) return StrapWearPageState.noData;
    if (!strapConnected) return StrapWearPageState.strapAway;
    if (charging) return StrapWearPageState.charging;
    if (_latestState == 'off') return StrapWearPageState.offWrist;
    if (partDay) return StrapWearPageState.partDay;
    return StrapWearPageState.onWrist;
  }

  String? get _latestState {
    final day = today.value ?? savedToday.value;
    final segments = day?.segments ?? const <WearSegment>[];
    return segments.isEmpty ? null : segments.last.state;
  }

  /// The latest segment, on its end time as `HH:mm`.
  String? get latestSegmentEnd {
    final day = today.value ?? savedToday.value;
    final segments = day?.segments ?? const <WearSegment>[];
    return segments.isEmpty ? null : segments.last.end;
  }

  /// The start (`HH:mm`) of the current worn stretch; null when today's last
  /// segment is not worn. The server splits segments at midnight, so a stretch
  /// that began yesterday starts at `00:00` today; read yesterday's last
  /// segment when it joins. One day back only.
  String? get wornSince => _stretch('worn')?.start;

  /// When the current off-wrist run started; null when not off wrist. Uses
  /// the same yesterday join rule as [wornSince].
  String? get offSince => _stretch('off')?.start;

  ({String start, bool crossedMidnight})? _stretch(String state) {
    final day = today.value ?? savedToday.value;
    final segments = day?.segments ?? const <WearSegment>[];
    if (segments.isEmpty) return null;
    final last = segments.last;
    if (last.state != state) return null;
    if (last.start == '00:00') {
      final yesterdayKey = shiftDayKey(todayDayKey(now: _now()), -1);
      final yesterday = week[yesterdayKey] ?? savedWeek[yesterdayKey];
      final previous = yesterday?.segments.lastOrNull;
      if (previous != null &&
          previous.state == state &&
          (previous.end == '24:00' || previous.end == '23:59')) {
        return (start: previous.start, crossedMidnight: true);
      }
    }
    return (start: last.start, crossedMidnight: false);
  }

  /// Off-wrist minutes for the current off run. A stretch that joined from
  /// yesterday crosses midnight, so count yesterday's part to 24:00 plus
  /// today's part to the latest segment end.
  int get offMinutes {
    final stretch = _stretch('off');
    if (stretch == null) return 0;
    final end = latestSegmentEnd ?? stretch.start;
    if (stretch.crossedMidnight) {
      return 1440 - _toMinutes(stretch.start) + _toMinutes(end);
    }
    return _minutesBetween(stretch.start, end);
  }

  /// Whether the strap buzzes when removed; null before it is read.
  bool? get reminderEnabled => reminder.value?.buzz;

  /// The footer line for [state].
  WearFooterNote get footerNote => switch (state) {
    StrapWearPageState.loading => WearFooterNote.readingWrist,
    StrapWearPageState.historyFailed => WearFooterNote.tryAgain,
    StrapWearPageState.noData => WearFooterNote.none,
    StrapWearPageState.offline => WearFooterNote.offline,
    StrapWearPageState.noPermission => WearFooterNote.none,
    StrapWearPageState.strapAway => WearFooterNote.outOfRange,
    StrapWearPageState.charging => WearFooterNote.seeYouSoon,
    StrapWearPageState.offWrist => WearFooterNote.putItOn,
    StrapWearPageState.partDay => WearFooterNote.gapsHurtScores,
    StrapWearPageState.onWrist => WearFooterNote.none,
  };

  /// Reads today's segments, the six days before it in one range request,
  /// the saved sync time, the off-body reminder and the notification
  /// permission. A reply from an older load never replaces a newer one.
  Future<void> load() {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    whyOpen.value = false;
    return _load(generation);
  }

  Future<void> _load(int generation) async {
    final todayKey = todayDayKey(now: _now());
    final reads = <Future<void>>[
      _readToday(generation, todayKey),
      _readWeek(generation, todayKey),
      _readSaved(),
      _readReminder(),
      _readPermission(),
    ];
    await Future.wait(reads);
    if (generation != _generation) return;
    status.value = LoadStatus.ready;
    update();
  }

  Future<void> _readToday(int generation, String todayKey) async {
    try {
      final read = await _wear.fetch(date: todayKey);
      if (generation != _generation) return;
      today.value = read;
      savedToday.value = read;
      historyFailed.value = false;
    } catch (_) {
      if (generation != _generation) return;
      historyFailed.value = today.value == null;
      savedToday.value ??= today.value;
    }
  }

  Future<void> _readWeek(int generation, String todayKey) async {
    try {
      final read = await _wear.fetchRange(
        from: shiftDayKey(todayKey, -6),
        to: shiftDayKey(todayKey, -1),
      );
      if (generation != _generation) return;
      for (final day in read.days) {
        week[day.dayKey] = day;
        savedWeek[day.dayKey] = day;
      }
    } catch (_) {
      if (generation != _generation) return;
      // A failed range keeps the saved copies, if any.
    }
  }

  Future<void> _readSaved() async {
    try {
      lastSyncAt.value = await _auth.readLastFetchAt();
      final name = await _auth.readName();
      final mac = await _auth.readMac();
      strapLabel.value = buildStrapLabel(name, mac);
    } catch (_) {
      // The hero caption is best-effort; the segments above still count.
    }
  }

  Future<void> _readReminder() async {
    try {
      reminder.value = await _offBody.fetch();
    } catch (_) {
      reminder.value = null;
    }
  }

  Future<void> _readPermission() async {
    try {
      notificationsGranted.value = await _permission.isGranted();
    } catch (_) {
      notificationsGranted.value = true;
    }
  }

  /// Retries today's read. Another call while one is open returns the open
  /// one.
  Future<void> retryHistory() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    final todayKey = todayDayKey(now: _now());
    retrying.value = true;
    final call = _readToday(generation, todayKey).whenComplete(() {
      retrying.value = false;
      if (generation != _generation) return;
      _inFlight = null;
      status.value = LoadStatus.ready;
      update();
    });
    _inFlight = call;
    return call;
  }

  /// Connects to the strap, then re-reads today's segments. A second call
  /// while one is open returns the open one; a failure sets [connectError].
  Future<void> scanStrap() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    final call = _scanStrap(generation).whenComplete(() {
      if (generation != _generation) return;
      _inFlight = null;
      status.value = LoadStatus.ready;
      update();
    });
    _inFlight = call;
    return call;
  }

  Future<void> _scanStrap(int generation) async {
    connecting.value = true;
    connectError.value = null;
    try {
      (await _band.open(BandSessionOp.strapConfig)).release();
      if (generation != _generation) return;
      await _readToday(generation, todayDayKey(now: _now()));
    } on BandUnavailable catch (error) {
      connectError.value = error.message;
    } catch (error) {
      AppLogger.instance.log(
        'Wear connect failed',
        tag: 'strap-wear',
        error: error,
      );
      connectError.value = bandFailureMessage(BandFailure.unreachable);
    } finally {
      connecting.value = false;
    }
  }

  /// Starts the Find buzz, or stops it while it runs. The banner shows the
  /// service's failure and tapping Find again retries.
  Future<void> buzzFind() {
    final service = _find;
    if (service == null) return Future<void>.value();
    return service.finding.value ? service.stop() : service.start();
  }

  /// Asks the phone for notification permission. A second call while one
  /// runs returns the running one.
  Future<void> allowNotifications() {
    final open = _permissionInFlight;
    if (open != null) return open;
    final call = _allowNotifications().whenComplete(
      () => _permissionInFlight = null,
    );
    _permissionInFlight = call;
    return call;
  }

  Future<void> _allowNotifications() async {
    try {
      await _permission.request();
      notificationsGranted.value = await _permission.isGranted();
      if (!notificationsGranted.value && await _blocked()) {
        await _openSettings();
      }
    } catch (error) {
      // The banner stays until the phone reports the permission.
      AppLogger.instance.log(
        'Wear allow failed',
        tag: 'strap-wear',
        error: error,
      );
    }
    update();
  }

  /// Reads the notification permission again after the app returns.
  Future<void> refreshPermission() async {
    await _readPermission();
    update();
  }

  /// Turns the strap's off-body buzz on or off. A second tap while one write
  /// is open returns the open one; a failure keeps the old value.
  Future<void> setReminderEnabled(bool on) {
    final open = _toggleInFlight;
    if (open != null) return open;
    final previous = reminder.value;
    reminderSaving.value = true;
    reminderError.value = null;
    final call = _offBody
        .setBuzz(on)
        .then((value) {
          reminder.value = value;
        })
        .catchError((Object error) {
          reminder.value = previous;
          reminderError.value = error;
        })
        .whenComplete(() {
          reminderSaving.value = false;
          _toggleInFlight = null;
        });
    _toggleInFlight = call;
    return call;
  }

  /// The 24 hour kinds for today, in IST hour order. Every hour follows its
  /// segment; the current hour is the accent bar when the strap is live.
  List<WearHourKind> get hourKinds {
    final day = today.value ?? savedToday.value;
    final segments = day?.segments ?? const <WearSegment>[];
    final nowWall = istWallClock(_now());
    final result = List<WearHourKind>.filled(24, WearHourKind.upcoming);
    for (var hour = 0; hour < 24; hour++) {
      result[hour] = _kindAt(segments, hour);
    }
    // The current hour is the accent bar when the strap is live.
    if (segments.isNotEmpty) {
      result[nowWall.hour] = WearHourKind.accent;
    }
    return result;
  }

  /// The kind of the segment that covers most of [hour]; [WearHourKind.gap]
  /// when no segment touches the hour. A gap is no wear evidence, not off.
  WearHourKind _kindAt(List<WearSegment> segments, int hour) {
    final hourStart = hour * 60;
    final hourEnd = hourStart + 60;
    WearSegment? best;
    var bestOverlap = 0;
    for (final segment in segments) {
      final from = _toMinutes(segment.start);
      final to = _toMinutes(segment.end);
      final overlap =
          (to < hourEnd ? to : hourEnd) - (from > hourStart ? from : hourStart);
      if (overlap > bestOverlap) {
        best = segment;
        bestOverlap = overlap;
      }
    }
    if (best == null) return WearHourKind.gap;
    return switch (best.state) {
      'charging' => WearHourKind.charging,
      'off' => WearHourKind.off,
      _ => WearHourKind.worn,
    };
  }

  /// Minutes between two `HH:mm` times of day, never negative.
  static int _minutesBetween(String start, String end) {
    final diff = _toMinutes(end) - _toMinutes(start);
    return diff < 0 ? 0 : diff;
  }

  /// Minutes into the day for `HH:mm`; `24:00` is 1440.
  static int _toMinutes(String time) {
    final parts = time.split(':');
    if (parts.length < 2) return 0;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    return hour * 60 + minute;
  }

  /// The worn minutes for the day at [dayKey]; null when unknown.
  int? wornMinFor(String dayKey) =>
      (week[dayKey] ?? savedWeek[dayKey])?.wornMin;

  /// The week dot for the day at [dayKey]: good at a full day (the served
  /// threshold, else today's [scoringFloorMin]), fair when the server does not
  /// flag it partial, low when partial with worn minutes, empty when it has no
  /// usable minute or was not served.
  WearDayKind dayKindFor(String dayKey) {
    final day = week[dayKey] ?? savedWeek[dayKey];
    final worn = day?.wornMin;
    if (day == null || worn == null) return WearDayKind.empty;
    if (worn >= (day.thresholdMin ?? scoringFloorMin)) return WearDayKind.good;
    return day.partial ? WearDayKind.low : WearDayKind.fair;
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
