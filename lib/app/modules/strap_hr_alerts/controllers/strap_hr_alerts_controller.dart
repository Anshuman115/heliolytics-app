import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/relative_time.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/hr_alerts/strap_hr_alerts_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';

/// The Heart-rate alerts states OpenPencil draws, in manifest order.
enum StrapHrAlertsPageState {
  thresholds,
  measuringInterval,
  off,
  saved,
  intervalTooSparse,
  reading,
  readFailed,
  saving,
  saveFailed,
  strapOffline,
}

/// The irregular rhythm switch's four drawn states.
enum AfRowState { off, on, sending, failed }

/// Strap › Heart-rate alerts: the low and high bpm thresholds and the
/// measuring interval, saved to the strap.
///
/// The settings come from [StrapHrAlertsService], which reads the
/// `strap-hr-alerts` capability fixture until a strap protocol exists. The
/// edits stay on this page until the owner saves them to the strap. Alerts
/// can buzz only at Continuous or 1 min; a slower interval pauses them.
class StrapHrAlertsController extends GetxController {
  StrapHrAlertsController({
    required StrapHrAlertsService hrAlerts,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required AfMonitoringService afMonitoring,
    DateTime Function()? now,
  }) : _hrAlerts = hrAlerts,
       _band = band,
       _sync = sync,
       _af = afMonitoring,
       _now = now ?? DateTime.now;

  static const String _logTag = 'hr_alerts';

  final StrapHrAlertsService _hrAlerts;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final AfMonitoringService _af;
  final DateTime Function() _now;

  /// The settings read from the strap; null until they read.
  final Rxn<StrapHrAlerts> settings = Rxn<StrapHrAlerts>();

  /// The draft low threshold; 0 is off.
  final RxInt lowBpm = 0.obs;

  /// The draft high threshold; 0 is off.
  final RxInt highBpm = 0.obs;

  /// The draft measuring interval.
  final Rx<HrMeasuringInterval> interval = HrMeasuringInterval.continuous.obs;

  /// When the settings last read, for the read age.
  final Rxn<DateTime> lastReadAt = Rxn<DateTime>();

  /// The last read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True while a save runs.
  final RxBool saving = false.obs;

  /// True when the last save failed; the draft keeps what the owner chose.
  final RxBool saveFailed = false.obs;

  /// True after a save lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

  /// True while the measuring interval sheet is open.
  final RxBool intervalSheetOpen = false.obs;

  /// True while an irregular rhythm write runs.
  final RxBool afSending = false.obs;

  /// True when the last irregular rhythm write failed; cleared by the next
  /// toggle and by a page load.
  final RxBool afFailed = false.obs;

  /// True while a connect from the offline banner runs.
  final RxBool connecting = false.obs;

  int _generation = 0;
  bool _writing = false;
  StrapHrAlerts? _failedDraft;
  Future<void>? _connectInFlight;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the strap settings. Each call is a new read; an older reply never
  /// replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    afFailed.value = false;
    status.value = LoadStatus.loading;
    try {
      final read = await _hrAlerts.fetch();
      if (generation != _generation) return;
      settings.value = read;
      lowBpm.value = read.lowBpm;
      highBpm.value = read.highBpm;
      interval.value = read.measuringInterval;
      lastReadAt.value = _now();
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Heart-rate alerts read failed',
        tag: _logTag,
        error: error,
      );
      status.value = LoadStatus.failed;
    }
  }

  /// The irregular rhythm row's state. The switch shows the stored value;
  /// a failed write leaves it unchanged. It does not depend on the save flow.
  AfRowState get afRowState {
    if (afSending.value) return AfRowState.sending;
    if (afFailed.value) return AfRowState.failed;
    return _af.enabled.value ? AfRowState.on : AfRowState.off;
  }

  /// The stored switch value, which the switch draws in every row state.
  bool get afOn => _af.enabled.value;

  /// Sends the opposite of the stored switch value to the strap. A tap while
  /// a write runs is ignored. A failure keeps the stored value and marks the
  /// failed state.
  Future<void> toggleAf() async {
    if (afSending.value) return;
    afSending.value = true;
    afFailed.value = false;
    try {
      await _af.setEnabled(!afOn);
    } catch (error) {
      AppLogger.instance.log(
        'Irregular rhythm write failed',
        tag: _logTag,
        error: error,
      );
      afFailed.value = true;
    } finally {
      afSending.value = false;
    }
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. a save is running,
  /// 2. the last save failed,
  /// 3. the measuring interval sheet is open,
  /// 4. a saved toast is showing,
  /// 5. the last read failed (or the strap returned no settings value),
  /// 6. a read is running and nothing has read yet,
  /// 7. the strap is disconnected while the last read stays on screen,
  /// 8. the measuring interval is too sparse for alerts,
  /// 9. both alerts are off,
  /// 10. thresholds on screen.
  StrapHrAlertsPageState get state {
    if (saving.value) return StrapHrAlertsPageState.saving;
    if (saveFailed.value) return StrapHrAlertsPageState.saveFailed;
    if (intervalSheetOpen.value) {
      return StrapHrAlertsPageState.measuringInterval;
    }
    if (saved.value) return StrapHrAlertsPageState.saved;
    if (status.value == LoadStatus.failed ||
        status.value == LoadStatus.notConfigured) {
      return StrapHrAlertsPageState.readFailed;
    }
    if (settings.value == null) {
      if (status.value == LoadStatus.loading) {
        return StrapHrAlertsPageState.reading;
      }
      return StrapHrAlertsPageState.readFailed;
    }
    if (!strapConnected) return StrapHrAlertsPageState.strapOffline;
    if (!interval.value.alertsOn && alertsOn) {
      return StrapHrAlertsPageState.intervalTooSparse;
    }
    if (!alertsOn) return StrapHrAlertsPageState.off;
    return StrapHrAlertsPageState.thresholds;
  }

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The current time from the injected clock, for the read age.
  DateTime get now => _now();

  /// True when at least one alert threshold is set.
  bool get alertsOn => lowBpm.value > 0 || highBpm.value > 0;

  /// The read age in the shared relative form; null before a read.
  String? get readAgo {
    final at = lastReadAt.value;
    return at == null ? null : timeAgo(at, _now());
  }

  /// Turns the low alert on or off. Turning it on fills in the band's low
  /// edge when it has no threshold yet; the strap write waits for Save.
  void setLowEnabled(bool on) {
    saved.value = false;
    if (saveFailed.value) {
      saveFailed.value = false;
      _failedDraft = null;
    }
    lowBpm.value = on ? (lowBpm.value > 0 ? lowBpm.value : bandMin) : 0;
  }

  /// Turns the high alert on or off. Turning it on fills in the band's high
  /// edge when it has no threshold yet; the strap write waits for Save.
  void setHighEnabled(bool on) {
    saved.value = false;
    if (saveFailed.value) {
      saveFailed.value = false;
      _failedDraft = null;
    }
    highBpm.value = on ? (highBpm.value > 0 ? highBpm.value : bandMax) : 0;
  }

  /// Steps the low threshold by [direction] within the band, never below
  /// the band's low edge.
  void stepLow(int direction) {
    saved.value = false;
    final current = lowBpm.value > 0 ? lowBpm.value : bandMin;
    lowBpm.value = (current + direction).clamp(bandMin, bandMax);
  }

  /// Steps the high threshold by [direction] within the band, never above
  /// the band's high edge.
  void stepHigh(int direction) {
    saved.value = false;
    final current = highBpm.value > 0 ? highBpm.value : bandMax;
    highBpm.value = (current + direction).clamp(bandMin, bandMax);
  }

  /// The band's low edge; 40 until the settings read.
  int get bandMin => settings.value?.bandMinBpm ?? 40;

  /// The band's high edge; 200 until the settings read.
  int get bandMax => settings.value?.bandMaxBpm ?? 200;

  /// Opens the measuring interval sheet.
  void openInterval() {
    saved.value = false;
    intervalSheetOpen.value = true;
  }

  /// Closes the measuring interval sheet.
  void closeInterval() => intervalSheetOpen.value = false;

  /// Picks the measuring interval the sheet draws. The strap write waits
  /// for Save, so this only changes the draft.
  void pickInterval(HrMeasuringInterval value) {
    saved.value = false;
    interval.value = value;
  }

  /// Saves the draft thresholds and interval to the strap. A second call
  /// while one runs returns false at once and writes nothing. A failure
  /// keeps the draft, marks the failed state and remembers the draft for
  /// [retrySave].
  Future<bool> save() {
    final read = settings.value;
    if (read == null) return Future<bool>.value(false);
    final draft = read.copyWith(
      lowBpm: lowBpm.value,
      highBpm: highBpm.value,
      measuringInterval: interval.value,
    );
    return _write(draft);
  }

  /// Sends the failed save again: the same draft the owner chose.
  Future<bool> retrySave() {
    final draft = _failedDraft;
    if (draft == null) return Future<bool>.value(false);
    return _write(draft);
  }

  /// Hides the saved toast.
  void dismissSaved() => saved.value = false;

  /// Asks the strap to connect, then reads the settings again. Another call
  /// while one runs returns the open one. A failure is logged and leaves the
  /// page as it was.
  Future<void> connect() {
    final open = _connectInFlight;
    if (open != null) return open;
    connecting.value = true;
    final call = _connect().whenComplete(() {
      _connectInFlight = null;
      connecting.value = false;
    });
    _connectInFlight = call;
    return call;
  }

  Future<void> _connect() async {
    try {
      await _sync.connect();
    } catch (error) {
      AppLogger.instance.log(
        'Heart-rate alerts connect failed',
        tag: _logTag,
        error: error,
      );
    }
    await load();
  }

  Future<bool> _write(StrapHrAlerts draft) async {
    if (_writing) return false;
    _writing = true;
    saving.value = true;
    saveFailed.value = false;
    saved.value = false;
    try {
      final savedSettings = await _hrAlerts.save(draft);
      settings.value = savedSettings;
      lastReadAt.value = _now();
      saved.value = true;
      _failedDraft = null;
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Heart-rate alerts save failed',
        tag: _logTag,
        error: error,
      );
      saveFailed.value = true;
      _failedDraft = draft;
      return false;
    } finally {
      saving.value = false;
      _writing = false;
    }
  }
}
