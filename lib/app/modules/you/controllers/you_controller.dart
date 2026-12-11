import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';

/// The states Pen draws for You & settings › You, named after the frames.
enum YouPageState {
  loaded,
  noRecords,
  profileEmpty,
  scoresMissing,
  recordsLoading,
  recordsError,
  bandOff,
  bandSetup,
  bandForwarding,
  bandDisconnected,
  cloudMissing,
  keyMissing,
}

/// What the Band alerts row reports, from the saved alert choice and the link.
enum YouBandAlertsStatus {
  /// The alert service has not read its saved state yet.
  unknown,

  /// Alerts are off and every setup gate passes.
  off,

  /// A permission or a forwarding target is missing.
  setupRequired,

  /// Alerts are on and the strap link is being made.
  connecting,

  /// Alerts are on and the strap link is up.
  forwarding,

  /// Alerts are on and the strap is not reachable.
  disconnected,
}

/// You & settings › You: the profile hero, the user's usual bands, the 30-day
/// records, today's scores, the strap card and the settings menu.
class YouController extends GetxController {
  YouController({
    required this.todayKey,
    required ProfileService profile,
    required DailyMetricsService metrics,
    required YourNormalService normal,
    required NotesService notes,
    required AuthKeyStorage auth,
    required ApiConfigStorage cloud,
    required BandAlertsService bandAlerts,
    required BandSessionService band,
  }) : _profileService = profile,
       _metrics = metrics,
       _normalService = normal,
       _notes = notes,
       _auth = auth,
       _cloud = cloud,
       _bandAlerts = bandAlerts,
       _band = band;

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
  final String todayKey;

  final ProfileService _profileService;
  final DailyMetricsService _metrics;
  final YourNormalService _normalService;
  final NotesService _notes;
  final AuthKeyStorage _auth;
  final ApiConfigStorage _cloud;
  final BandAlertsService _bandAlerts;
  final BandSessionService _band;

  /// The records card: loading, the served 30 days, or the card's own error.
  final Rx<LoadStatus> recordsStatus = LoadStatus.loading.obs;

  /// The days the records card reads, as the server returned them.
  final RxList<DayMetric> days = <DayMetric>[].obs;

  /// The served row for [todayKey], or null when the day has none.
  final Rxn<DayMetric> today = Rxn<DayMetric>();

  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();
  final Rxn<YourNormal> normal = Rxn<YourNormal>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final RxnBool cloudConfigured = RxnBool();
  final RxnBool authKeySaved = RxnBool();
  final RxnString strapName = RxnString();
  final RxnString strapSuffix = RxnString();
  final Rxn<DateTime> syncedAt = Rxn<DateTime>();
  final RxnInt batteryPercent = RxnInt();

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the records, the profile, the usual bands, the day's notes and the
  /// phone's strap settings in parallel.
  Future<void> load() async {
    days.clear();
    today.value = null;
    profile.value = null;
    normal.value = null;
    dayNotes.value = null;
    cloudConfigured.value = null;
    authKeySaved.value = null;
    strapName.value = null;
    strapSuffix.value = null;
    syncedAt.value = null;
    batteryPercent.value = null;
    await Future.wait([
      _readDevice(),
      _readProfile(),
      _readNormal(),
      _readNotes(),
      _readRecords(),
    ]);
  }

  /// Reads the records card again after its own error.
  Future<void> retryRecords() => _readRecords();

  /// The page state Pen names, from the loaded data. First match wins:
  ///
  /// 1. `recordsLoading`: the records card is still reading, so its loading
  ///    frame stands for the first paint.
  /// 2. `cloudMissing`: no cloud origin and key, which stops every read.
  /// 3. `recordsError`: the records run failed.
  /// 4. `bandSetup`: a permission or a forwarding target is missing.
  /// 5. `profileEmpty`: the profile has no name.
  /// 6. `scoresMissing`: today has neither a readiness nor a sleep score.
  /// 7. `noRecords`: fewer than [recordMinDays] days carry a card value.
  /// 8. `keyMissing`: no strap auth key on the phone.
  /// 9. `bandDisconnected`: alerts on, gates pass, the strap is away.
  /// 10. `bandOff`: gates pass, alerts off.
  /// 11. `bandForwarding`: alerts on and forwarding.
  /// 12. `loaded`: everything present. Pen draws this and `bandForwarding`
  ///     the same, so this state stands for the page before the alert
  ///     service reports its saved choice.
  YouPageState get pageState {
    if (recordsStatus.value == LoadStatus.loading) {
      return YouPageState.recordsLoading;
    }
    if (cloudConfigured.value == false) return YouPageState.cloudMissing;
    if (recordsStatus.value != LoadStatus.ready) {
      return YouPageState.recordsError;
    }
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
        return YouPageState.loaded;
    }
  }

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
    if (!alerts.isReady) return YouBandAlertsStatus.setupRequired;
    if (!alerts.config.enabled) return YouBandAlertsStatus.off;
    switch (alerts.runtime) {
      case BandAlertsRuntime.forwarding:
        return YouBandAlertsStatus.forwarding;
      case BandAlertsRuntime.actionNeeded:
        return YouBandAlertsStatus.setupRequired;
      case BandAlertsRuntime.waitingForStrap:
      case BandAlertsRuntime.busy:
      case BandAlertsRuntime.off:
        break;
    }
    final link = _band.snapshot.value;
    if (link.isConnecting || _band.connectPhase.value != null) {
      return YouBandAlertsStatus.connecting;
    }
    return YouBandAlertsStatus.disconnected;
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

  Future<void> _readRecords() async {
    recordsStatus.value = LoadStatus.loading;
    days.clear();
    today.value = null;
    final to = todayKey;
    final from = shiftDayKey(to, -(recordDays - 1));
    try {
      final fetched = await _metrics.fetchRange(from: from, to: to);
      days.assignAll(fetched);
      today.value = _dayOn(fetched, to);
      recordsStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      recordsStatus.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
      _log('You records failed', error);
    } catch (error) {
      recordsStatus.value = LoadStatus.failed;
      _log('You records failed', error);
    }
  }

  Future<void> _readProfile() async {
    try {
      profile.value = await _profileService.fetchProfile();
    } catch (error) {
      _log('You profile failed', error);
    }
  }

  Future<void> _readNormal() async {
    try {
      normal.value = await _normalService.fetchDay(todayKey);
    } catch (error) {
      _log('You baselines failed', error);
    }
  }

  Future<void> _readNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(todayKey);
    } catch (error) {
      _log('You notes failed', error);
    }
  }

  Future<void> _readDevice() async {
    final readings = await Future.wait<Object?>([
      _read(() => _auth.readName()),
      _read(() => _auth.readMac()),
      _read(() => _auth.readLastFetchAt()),
      _read(() => _auth.readBattery()),
      _read(() => _auth.hasKey()),
      _read(() => _cloud.isConfigured()),
    ]);
    strapName.value = readings[0] as String?;
    final mac = readings[1] as String?;
    strapSuffix.value = mac == null ? null : _lastFour(mac);
    syncedAt.value = readings[2] as DateTime?;
    batteryPercent.value = readings[3] as int?;
    authKeySaved.value = readings[4] as bool?;
    cloudConfigured.value = readings[5] as bool?;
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
