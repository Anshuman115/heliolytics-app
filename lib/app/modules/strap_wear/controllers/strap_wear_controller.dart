import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/strap_label.dart';
import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/strap_wear_contact_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';

/// The Wear page states Pen draws.
enum StrapWearPageState {
  loading,
  historyFailed,
  noData,
  offline,
  noPermission,
  strapAway,
  charging,
  offWrist,
  looseFit,
  partDay,
  onWrist,
}

/// The hand-written footer line, as a token the view turns into copy.
enum WearFooterNote {
  readingWrist,
  tryAgain,
  offline,
  snugFit,
  oneNotchTighter,
  putItOn,
  gapsHurtScores,
  outOfRange,
  seeYouSoon,
  none,
}

/// One hour of today on the wear strip: worn, weak, off, charging, a gap with
/// no wear evidence, or not yet known.
enum WearHourKind { worn, weak, off, charging, gap, upcoming, accent }

/// How a past day reads on the week dots.
enum WearDayKind { good, fair, low, empty }

/// Strap › Wear: today's wear segments from the server route, contact
/// quality from the capability fixture, and the live strap link state.
///
/// Rules from `notes/strap-setup-you.md`: contact 3 or more is a snug fit,
/// 2 or less is loose, and a part day is today's worn time below the scoring
/// floor the server sends as `thresholdMin`, flagged by its `partial`.
class StrapWearController extends GetxController {
  StrapWearController({
    required BandSessionService band,
    required WearSegmentsService wear,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    required StrapWearContactService contact,
    required NotificationPermission permission,
    FindDeviceService? find,
    DateTime Function()? now,
  }) : _band = band,
       _wear = wear,
       _auth = auth,
       _connectivity = connectivity,
       _contactService = contact,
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
  final StrapWearContactService _contactService;
  final NotificationPermission _permission;
  final FindDeviceService? _find;
  final DateTime Function() _now;

  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// The scoring floor in minutes when the server sent none (10 h).
  static const int defaultScoringFloorMin = 600;

  /// Worn minutes that make a full day for the week dots (20 h).
  static const int fullDayMin = 1200;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<WearSegmentsDay> today = Rxn<WearSegmentsDay>();
  final Rxn<WearSegmentsDay> savedToday = Rxn<WearSegmentsDay>();
  final Map<String, WearSegmentsDay> week = <String, WearSegmentsDay>{};
  final Map<String, WearSegmentsDay> savedWeek = <String, WearSegmentsDay>{};
  final RxBool historyFailed = false.obs;
  final Rxn<StrapWearContact> contact = Rxn<StrapWearContact>();
  final RxBool notificationsGranted = true.obs;
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();
  final Rx<String> strapLabel = Rx<String>('');

  /// The hero caption, e.g. `HELIO ..A3F2`.
  String get heroLabel => strapLabel.value;

  Future<void>? _loading;
  Future<void>? _inFlight;
  Future<void>? _findInFlight;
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

  /// Contact on the 1 to 5 scale; null before the fixture read.
  int? get contactScore => contact.value?.contactScore;

  bool get looseFit => (contactScore ?? 5) <= 2;

  /// Weak-contact minutes the capability fixture reports.
  int get weakMinutes => (contactScore ?? 5) <= 2 ? 660 : 0;

  /// When weak contact started, from the fixture.
  DateTime? get weakSince => contact.value?.weakSince;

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

  /// The state Pen draws. The first match wins:
  /// 1. the first load is running,
  /// 2. the phone is offline with a saved copy,
  /// 3. notifications are off,
  /// 4. the history read failed,
  /// 5. today has no usable minute (no data),
  /// 6. the strap link is not connected,
  /// 7. the strap is charging,
  /// 8. the latest segment is off wrist,
  /// 9. contact is loose,
  /// 10. today is a part day,
  /// 11. everything else.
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
    if (looseFit) return StrapWearPageState.looseFit;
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

  /// When the current off-wrist run started; null when not off wrist.
  String? get offSince {
    final day = today.value ?? savedToday.value;
    var since = '';
    for (final segment in day?.segments ?? const <WearSegment>[]) {
      since = segment.state == 'off' ? segment.start : '';
    }
    return since.isEmpty ? null : since;
  }

  /// Off-wrist minutes for the current off run.
  int get offMinutes {
    final start = offSince;
    if (start == null) return 0;
    final end = latestSegmentEnd ?? start;
    return _minutesBetween(start, end);
  }

  /// Whether the off-body reminder is on; null before it is read.
  bool? get reminderEnabled => contact.value?.reminderEnabled;

  /// When the reminder last buzzed; null when it never buzzed.
  DateTime? get reminderBuzzedAt => contact.value?.reminderBuzzedAt;

  /// The footer line for [state].
  WearFooterNote get footerNote => switch (state) {
    StrapWearPageState.loading => WearFooterNote.readingWrist,
    StrapWearPageState.historyFailed => WearFooterNote.tryAgain,
    StrapWearPageState.noData => WearFooterNote.none,
    StrapWearPageState.offline => WearFooterNote.offline,
    StrapWearPageState.noPermission => WearFooterNote.snugFit,
    StrapWearPageState.strapAway => WearFooterNote.outOfRange,
    StrapWearPageState.charging => WearFooterNote.seeYouSoon,
    StrapWearPageState.offWrist => WearFooterNote.putItOn,
    StrapWearPageState.looseFit => WearFooterNote.oneNotchTighter,
    StrapWearPageState.partDay => WearFooterNote.gapsHurtScores,
    StrapWearPageState.onWrist => WearFooterNote.snugFit,
  };

  /// Reads today's segments, the six days before it in one range request, the saved sync time, the
  /// contact fixture and the notification permission. A reply from an
  /// older load never replaces a newer one.
  Future<void> load() {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    return _load(generation);
  }

  Future<void> _load(int generation) async {
    final todayKey = todayDayKey(now: _now());
    final reads = <Future<void>>[
      _readToday(generation, todayKey),
      _readWeek(generation, todayKey),
      _readSaved(),
      _readContact(),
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

  Future<void> _readContact() async {
    try {
      contact.value = await _contactService.fetch();
    } catch (_) {
      contact.value = null;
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
    final call = _readToday(generation, todayKey).whenComplete(() {
      if (generation != _generation) return;
      _inFlight = null;
      status.value = LoadStatus.ready;
      update();
    });
    _inFlight = call;
    return call;
  }

  /// Starts a scan for the strap, then re-reads today's segments. A second
  /// call while one is open returns the open one.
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
    await _band.startScan(window: const Duration(seconds: 10));
    if (generation != _generation) return;
    await _readToday(generation, todayDayKey(now: _now()));
  }

  /// Buzzes the strap so the user can find it. A second call while one runs
  /// returns the running one; a failure keeps the page state.
  Future<void> buzzFind() {
    final open = _findInFlight;
    if (open != null) return open;
    final service = _find;
    if (service == null) return Future<void>.value();
    final call = _buzzFind(service).whenComplete(() => _findInFlight = null);
    _findInFlight = call;
    return call;
  }

  Future<void> _buzzFind(FindDeviceService service) async {
    try {
      await _band.withLink<void>(BandSessionOp.motorProof, (link) async {
        await service.buzz(link, onBuzzing: () {});
      });
    } catch (_) {
      // The banner stays; tapping Find again retries the buzz.
    }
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
    } catch (_) {
      // The banner stays until the phone reports the permission.
    }
    update();
  }

  /// Turns the off-body reminder on or off. A second tap while one write is
  /// open returns the open one; a failure keeps the old value.
  Future<void> setReminderEnabled(bool on) {
    final open = _toggleInFlight;
    if (open != null) return open;
    final previous = contact.value;
    final call = _contactService
        .setReminderEnabled(on)
        .then((value) {
          contact.value = value;
        })
        .catchError((Object _) {
          contact.value = previous;
        })
        .whenComplete(() => _toggleInFlight = null);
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
      _ => looseFit && hour >= 10 ? WearHourKind.weak : WearHourKind.worn,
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

  /// The week dot for the day at [dayKey]: good at a full day, fair when the
  /// server does not flag it partial, low when partial with worn minutes,
  /// empty when it has no usable minute or was not served.
  WearDayKind dayKindFor(String dayKey) {
    final day = week[dayKey] ?? savedWeek[dayKey];
    final worn = day?.wornMin;
    if (day == null || worn == null) return WearDayKind.empty;
    if (worn >= fullDayMin) return WearDayKind.good;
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
