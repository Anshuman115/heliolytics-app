import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// The states OpenPencil draws for You & settings › You, named after the frames.
enum YouPageState {
  loaded,
  noRecords,
  profileEmpty,
  scoresMissing,
  recordsLoading,
  recordsError,
  profileFailed,
  offline,
  bandOff,
  bandSetup,
  bandForwarding,
  bandDisconnected,
  keyMissing,
}

/// What the Band alerts row reports, from the saved alert choice and the link.
enum YouBandAlertsStatus {
  /// The alert service has not read its saved state yet.
  unknown,

  /// Alerts are off.
  off,

  /// Alerts are on and a permission or a forwarding target is missing.
  setupRequired,

  /// Alerts are on and the strap link is being made.
  connecting,

  /// Alerts are on and the strap link is up.
  forwarding,

  /// Alerts are on and the strap is not reachable.
  disconnected,

  /// Alerts are on and wait while a sync holds the strap.
  paused,
}

/// You & settings › You: the profile hero, the user's usual bands, the 30-day
/// records, today's scores, the strap card and the settings menu.
class YouController extends GetxController {
  YouController({
    required TodayDayKeyService dayKey,
    required ProfileService profile,
    required DailyMetricsService metrics,
    required YourNormalService normal,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    required BandAlertsService bandAlerts,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required ReleaseService releases,
    required AiSettingsService ai,
    required this.server,
  }) : _dayKey = dayKey,
       _releases = releases,
       _ai = ai,
       _profileService = profile,
       _metrics = metrics,
       _normalService = normal,
       _auth = auth,
       _connectivity = connectivity,
       _bandAlerts = bandAlerts,
       _band = band,
       _sync = sync;

  /// The records card reads the [recordDays] days ending today.
  static const int recordDays = 30;

  /// Fewer days than this with a value leaves the card saying no records yet.
  static const int recordMinDays = 3;

  /// Signal ids the baselines card names, as `GET /api/your-normal` serves them.
  static const String hrvSignalId = 'hrv';
  static const String rhrSignalId = 'rhr';
  static const String breathSignalId = 'breath';
  static const String tempSignalId = 'temp';

  /// The last day of the records window and today's scores.
  String get todayKey => _dayKey.today.value;

  final TodayDayKeyService _dayKey;
  final ProfileService _profileService;
  final DailyMetricsService _metrics;
  final YourNormalService _normalService;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final BandAlertsService _bandAlerts;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final ReleaseService _releases;
  final AiSettingsService _ai;
  final ServerConnection server;

  /// The records card: loading, the served 30 days, or the card's own error.
  final Rx<LoadStatus> recordsStatus = LoadStatus.loading.obs;

  /// The days the records card reads, as the server returned them.
  final RxList<DayMetric> days = <DayMetric>[].obs;

  /// The served row for [todayKey], or null when the day has none.
  final Rxn<DayMetric> today = Rxn<DayMetric>();

  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();

  /// The profile read: loading, the served profile, or the profile card's own
  /// failure. Only [LoadStatus.failed] replaces the profile card.
  final Rx<LoadStatus> profileStatus = LoadStatus.loading.obs;

  /// True when the page shows saved copies, because the phone could not reach
  /// the server. Taken when the reads of a load are done.
  final RxBool offline = false.obs;
  final Rxn<YourNormal> normal = Rxn<YourNormal>();
  final RxnBool authKeySaved = RxnBool();

  /// True when the strap refused the saved key. Read with the phone's strap
  /// settings.
  final RxBool authKeyRejected = false.obs;

  /// True once the phone's strap settings were read; a value still null then
  /// could not be read.
  final RxBool deviceRead = false.obs;

  /// True when the usual bands could not be read, so a missing band is not one
  /// still building.
  final RxBool normalFailed = false.obs;
  final RxnString strapName = RxnString();
  final RxnString strapSuffix = RxnString();
  final RxnInt batteryPercent = RxnInt();

  /// The newer release's version, or null.
  String? get availableVersion => _releases.availableVersion;

  /// The AI service as last read; null while the server has not said.
  AiSettings? get ai => _ai.settings.value;

  /// True when [batteryPercent] is a saved level: the strap is not connected.
  bool get batteryIsLastRead =>
      batteryPercent.value != null && !_band.snapshot.value.isConnected;

  /// When the last full sync finished, the same time Today and Strap show.
  Rxn<DateTime> get syncedAt => _sync.lastSyncDone;

  /// Moves on every [load], so a slow earlier read cannot write over a
  /// newer one.
  int _generation = 0;

  /// Moves on every profile read, so a slow earlier Try again cannot write
  /// over a newer one.
  int _profileReads = 0;

  /// Reloads the page when the IST day changes.
  Worker? _newDay;

  /// Follows the sync runs. The page is built at launch, so without this it
  /// keeps what it read before the sync: the old scores, the old battery and
  /// the old last-sync time.
  Worker? _syncEnded;

  /// Follows the level the connected strap reports.
  Worker? _liveBattery;

  @override
  void onInit() {
    super.onInit();
    _newDay = ever<String>(_dayKey.today, (_) => unawaited(load()));
    _syncEnded = ever<SyncRunSnapshot>(_sync.run, _onSyncRun);
    _liveBattery = ever<StrapBatteryStatus?>(_band.batteryStatus, (status) {
      if (status != null) batteryPercent.value = status.level;
    });
    unawaited(load());
  }

  /// A run that ended may have moved the battery, and an accepted upload also
  /// moved the scores, so it reloads the whole page. A
  /// run with nothing uploaded only re-reads the strap row, so the page does
  /// not blank on every quiet auto-sync.
  void _onSyncRun(SyncRunSnapshot run) {
    if (!run.hasEnded) return;
    if (run.outcome is SyncAccepted) {
      unawaited(load());
    } else {
      unawaited(_readDevice(_generation));
    }
  }

  @override
  void onClose() {
    _newDay?.dispose();
    _syncEnded?.dispose();
    _liveBattery?.dispose();
    _generation++;
    super.onClose();
  }

  /// Reads the records, the profile, the usual bands and the phone's strap
  /// settings in parallel.
  Future<void> load() async {
    final generation = ++_generation;
    days.clear();
    today.value = null;
    profile.value = null;
    profileStatus.value = LoadStatus.loading;
    offline.value = false;
    normal.value = null;
    normalFailed.value = false;
    deviceRead.value = false;
    authKeySaved.value = null;
    strapName.value = null;
    strapSuffix.value = null;
    batteryPercent.value = null;
    await Future.wait([
      _readDevice(generation),
      _readProfile(generation),
      _readNormal(generation),
      _readRecords(generation),
      _readAi(),
    ]);
    _syncOffline(generation);
  }

  /// Reads again every part of the page whose last read failed: one Retry, or
  /// a return to the tab, clears them all. Does nothing when none failed.
  Future<void> retryFailed() async {
    final generation = _generation;
    final records = recordsStatus.value == LoadStatus.failed;
    final profile = profileStatus.value == LoadStatus.failed;
    if (!records && !profile) return;
    await Future.wait([
      if (records) _readRecords(generation),
      if (profile) _readProfile(generation),
      if (normal.value == null) _readNormal(generation),
      if (ai == null) _readAi(),
    ]);
    _syncOffline(generation);
  }

  /// Reads the profile again after the profile card's own failure. It belongs
  /// to the current load, so it does not drop that load's other reads.
  Future<void> retryProfile() async {
    final generation = _generation;
    await _readProfile(generation);
    _syncOffline(generation);
  }

  /// Reads the name, battery and key again after a page that may have changed
  /// them.
  Future<void> refreshDevice() => _readDevice(_generation);

  /// The page state OpenPencil names, from the loaded data. First match wins:
  ///
  /// 1. `recordsLoading`: the records card is still reading, so its loading
  ///    frame stands for the first paint.
  /// 2. `recordsError`: the records run failed.
  /// 3. `profileFailed`: the profile read failed; the card says so and the
  ///    rest of the page stays.
  /// 4. `offline`: the page shows saved copies.
  /// 5. `bandSetup`: alerts on, and a permission or a forwarding target is
  ///    missing.
  /// 6. `profileEmpty`: the profile has no name.
  /// 7. `scoresMissing`: today has neither a readiness nor a sleep score.
  /// 8. `noRecords`: fewer than [recordMinDays] days carry a card value.
  /// 9. `keyMissing`: no strap auth key on the phone.
  /// 10. `bandDisconnected`: alerts on, gates pass, the strap is away.
  /// 11. `bandOff`: gates pass, alerts off.
  /// 12. `bandForwarding`: alerts on and forwarding.
  /// 13. `loaded`: everything present. OpenPencil draws this and `bandForwarding`
  ///     the same, so this state stands for the page before the alert
  ///     service reports its saved choice.
  YouPageState get pageState {
    if (recordsStatus.value == LoadStatus.loading) {
      return YouPageState.recordsLoading;
    }
    if (recordsStatus.value != LoadStatus.ready) {
      return YouPageState.recordsError;
    }
    if (profileFailed) return YouPageState.profileFailed;
    if (offline.value) return YouPageState.offline;
    final alerts = bandAlertsStatus;
    if (alerts == YouBandAlertsStatus.setupRequired) {
      return YouPageState.bandSetup;
    }
    if (profileEmpty) return YouPageState.profileEmpty;
    if (!hasScores) return YouPageState.scoresMissing;
    if (!hasRecords) return YouPageState.noRecords;
    if (authKeySaved.value == false) return YouPageState.keyMissing;
    switch (alerts) {
      case YouBandAlertsStatus.disconnected:
        return YouPageState.bandDisconnected;
      case YouBandAlertsStatus.off:
        return YouPageState.bandOff;
      case YouBandAlertsStatus.forwarding:
        return YouPageState.bandForwarding;
      case YouBandAlertsStatus.unknown:
      case YouBandAlertsStatus.connecting:
      case YouBandAlertsStatus.setupRequired:
      case YouBandAlertsStatus.paused:
        return YouPageState.loaded;
    }
  }

  /// True when the profile read failed and the profile card says so.
  bool get profileFailed => profileStatus.value == LoadStatus.failed;

  /// True until the first profile read answers.
  bool get profileLoading =>
      profile.value == null && profileStatus.value == LoadStatus.loading;

  /// The profile hero's name; null until the profile has one.
  String? get name => profile.value?.name;

  /// True when the profile has no name to show.
  bool get profileEmpty {
    final value = name;
    return value == null || value.trim().isEmpty;
  }

  /// Whole years from the birth date to [todayKey].
  int? get age {
    final birth = profile.value?.birthDate;
    if (birth == null) return null;
    final today = dayKeyToDate(todayKey);
    var years = today.year - birth.year;
    if (today.month < birth.month ||
        (today.month == birth.month && today.day < birth.day)) {
      years--;
    }
    return years < 0 ? null : years;
  }

  double? get heightCm => profile.value?.heightCm;

  double? get weightKg => profile.value?.weightKg;

  /// Today's recovery score, the readiness the server computed.
  int? get todayRecovery => today.value?.readiness;

  /// Today's sleep score.
  int? get todaySleepScore => today.value?.sleepScore;

  /// True when the hero has at least one of the two scores to show.
  bool get hasScores => todayRecovery != null || todaySleepScore != null;

  /// The usual band for one signal, or null while it is still building.
  YourNormalSignal? baseline(String id) => normal.value?.signal(id);

  YourNormalSignal? get hrvBaseline => baseline(hrvSignalId);

  YourNormalSignal? get rhrBaseline => baseline(rhrSignalId);

  YourNormalSignal? get breathBaseline => baseline(breathSignalId);

  YourNormalSignal? get tempBaseline => baseline(tempSignalId);

  /// The day with the most sleep minutes; ties go to the newest day.
  DayMetric? get bestSleepDay => _newestMax<int>((day) => day.sleepMins);

  int? get bestSleepMins => bestSleepDay?.sleepMins;

  int? get bestSleepScore => bestSleepDay?.sleepScore;

  /// The day with the highest readiness; ties go to the newest day.
  DayMetric? get peakRecoveryDay => _newestMax<int>((day) => day.readiness);

  int? get peakRecovery => peakRecoveryDay?.readiness;

  /// The day with the highest training load; ties go to the newest day.
  DayMetric? get maxLoadDay => _newestMax<double>((day) => day.trainingLoad);

  double? get maxLoad => maxLoadDay?.trainingLoad;

  /// Days with a workout or an auto-detected activity.
  int get activeDays =>
      days.where((day) => day.workoutCount + day.autoActivityCount >= 1).length;

  /// Every step the window holds.
  int get totalSteps {
    var total = 0;
    for (final day in days) {
      total += day.steps ?? 0;
    }
    return total;
  }

  /// Days that carry a value the records card shows.
  int get recordDaysWithValues {
    var count = 0;
    for (final day in days) {
      if (_carriesRecord(day)) count++;
    }
    return count;
  }

  /// True from [recordMinDays] days with a value; fewer is a page with no
  /// records yet.
  bool get hasRecords => recordDaysWithValues >= recordMinDays;

  static bool _carriesRecord(DayMetric day) =>
      day.sleepMins != null ||
      day.readiness != null ||
      day.trainingLoad != null ||
      day.steps != null ||
      day.workoutCount + day.autoActivityCount >= 1;

  /// What the Band alerts row reports.
  YouBandAlertsStatus get bandAlertsStatus {
    final alerts = _bandAlerts.alerts.value;
    if (alerts.isLoading) return YouBandAlertsStatus.unknown;
    if (!alerts.config.enabled) return YouBandAlertsStatus.off;
    if (!alerts.isReady) return YouBandAlertsStatus.setupRequired;
    final link = _band.snapshot.value;
    return switch (bandAlertsRunState(
      runtime: alerts.runtime,
      linkUp:
          link.isConnected ||
          link.isConnecting ||
          _band.connectPhase.value != null,
    )) {
      BandAlertsRunState.forwarding => YouBandAlertsStatus.forwarding,
      BandAlertsRunState.actionNeeded => YouBandAlertsStatus.setupRequired,
      BandAlertsRunState.connecting => YouBandAlertsStatus.connecting,
      BandAlertsRunState.disconnected => YouBandAlertsStatus.disconnected,
      BandAlertsRunState.paused => YouBandAlertsStatus.paused,
    };
  }

  DayMetric? _newestMax<T extends num>(T? Function(DayMetric day) value) {
    DayMetric? best;
    num? bestValue;
    for (final day in days) {
      final candidate = value(day);
      if (candidate == null) continue;
      if (best == null ||
          candidate > bestValue! ||
          (candidate == bestValue && day.dayKey.compareTo(best.dayKey) > 0)) {
        best = day;
        bestValue = candidate;
      }
    }
    return best;
  }

  Future<void> _readRecords(int generation) async {
    recordsStatus.value = LoadStatus.loading;
    days.clear();
    today.value = null;
    final to = todayKey;
    final from = shiftDayKey(to, -(recordDays - 1));
    try {
      final fetched = await _metrics.fetchRange(from: from, to: to);
      if (generation != _generation) return;
      days.assignAll(fetched);
      today.value = _dayOn(fetched, to);
      recordsStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      recordsStatus.value = LoadStatus.failed;
      _log('You records failed', error);
    } catch (error) {
      if (generation != _generation) return;
      recordsStatus.value = LoadStatus.failed;
      _log('You records failed', error);
    }
  }

  Future<void> _readProfile(int generation) async {
    final read = ++_profileReads;
    profileStatus.value = LoadStatus.loading;
    try {
      final loaded = await _profileService.fetchProfile();
      if (generation != _generation || read != _profileReads) return;
      profile.value = loaded;
      profileStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation || read != _profileReads) return;
      profileStatus.value = LoadStatus.failed;
      _log('You profile failed', error);
    } catch (error) {
      if (generation != _generation || read != _profileReads) return;
      profileStatus.value = LoadStatus.failed;
      _log('You profile failed', error);
    }
  }

  /// Takes the saved-copy report once the reads of load [generation] are done.
  void _syncOffline(int generation) {
    if (generation != _generation) return;
    offline.value = _connectivity.offline.value;
  }

  Future<void> _readNormal(int generation) async {
    try {
      final loaded = await _normalService.fetchDay(todayKey);
      if (generation != _generation) return;
      normal.value = loaded;
      normalFailed.value = false;
    } catch (error) {
      if (generation == _generation) normalFailed.value = true;
      _log('You baselines failed', error);
    }
  }

  Future<void> _readAi() async {
    try {
      await _ai.refreshSettings();
    } on AiServerTooOld {
      return;
    } catch (error) {
      _log('You AI settings failed', error);
    }
  }

  Future<void> _readDevice(int generation) async {
    final readings = await Future.wait<Object?>([
      _read(() => _auth.readName()),
      _read(() => _auth.readMac()),
      _read(() => _auth.readBattery()),
      _read(() => _auth.hasKey()),
    ]);
    if (generation != _generation) return;
    strapName.value = readings[0] as String?;
    final mac = readings[1] as String?;
    strapSuffix.value = mac == null ? null : _lastFour(mac);
    batteryPercent.value =
        _band.batteryStatus.value?.level ?? readings[2] as int?;
    authKeySaved.value = readings[3] as bool?;
    authKeyRejected.value =
        authKeySaved.value == true && _band.automaticConnectBlocked;
    deviceRead.value = true;
  }

  /// A phone setting read; a failing store leaves the value null.
  Future<T?> _read<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  static String _lastFour(String mac) {
    final hex = mac.replaceAll(':', '');
    return hex.length <= 4 ? hex : hex.substring(hex.length - 4);
  }

  static DayMetric? _dayOn(List<DayMetric> source, String dayKey) {
    for (final day in source) {
      if (day.dayKey == dayKey) return day;
    }
    return null;
  }

  static void _log(String message, Object error) =>
      AppLogger.instance.log(message, tag: 'you', error: error);
}
