import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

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
  notConfirmed,
}

/// The irregular rhythm switch's four drawn states.
enum AfRowState { off, on, sending, failed }

/// What the strap last reported for the settings this page draws. A null value
/// is a setting the strap does not report; 0 is off.
class HrStrapSettings {
  const HrStrapSettings({
    this.high,
    this.low,
    this.interval,
    this.stressBuzz,
    this.highChoices = const [],
    this.lowChoices = const [],
    this.intervalChoices = const [],
  });

  final int? high;
  final int? low;
  final int? interval;
  final bool? stressBuzz;
  final List<int> highChoices;
  final List<int> lowChoices;
  final List<int> intervalChoices;

  bool get hasAlerts => high != null || low != null;
}

/// Strap › Heart-rate alerts: the low and high bpm thresholds and the
/// measuring interval, saved to the strap.
///
/// The threshold and interval edits stay on this page until the owner saves
/// them; the switches under them write at once.
class StrapHrAlertsController extends GetxController {
  StrapHrAlertsController({
    required StrapHealthSettingsService settings,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required AfMonitoringService afMonitoring,
    DateTime Function()? now,
  }) : _settings = settings,
       _band = band,
       _sync = sync,
       _af = afMonitoring,
       _now = now ?? DateTime.now;

  static const String _logTag = 'hr_alerts';

  final StrapHealthSettingsService _settings;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final AfMonitoringService _af;
  final DateTime Function() _now;

  /// The strap's settings as last read or pushed; null before the first read.
  /// Kept when the link drops.
  final Rxn<HrStrapSettings> held = Rxn<HrStrapSettings>();

  /// The draft low threshold; 0 is off.
  final RxInt lowBpm = 0.obs;

  /// The draft high threshold; 0 is off.
  final RxInt highBpm = 0.obs;

  /// The draft measuring interval, as the strap counts it.
  final RxInt interval = 0.obs;

  /// When the settings last read, for the read age.
  final Rxn<DateTime> lastReadAt = Rxn<DateTime>();

  /// The last read's own state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// Why the last read failed; null when the failure gave no reason.
  final RxnString readError = RxnString();

  /// True while a save runs.
  final RxBool saving = false.obs;

  /// True when the last save failed; the draft keeps what the owner chose.
  final RxBool saveFailed = false.obs;

  /// Why the last save failed; null when the failure gave no reason.
  final RxnString saveError = RxnString();

  /// Set when the strap holds another value than the last save sent.
  final Rxn<StrapHealthUnconfirmed> unconfirmed = Rxn();

  /// True after a save lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

  /// True while the measuring interval sheet is open.
  final RxBool intervalSheetOpen = false.obs;

  /// True while an irregular rhythm write runs.
  final RxBool afSending = false.obs;

  /// True when the last irregular rhythm write failed; cleared by the next
  /// toggle and by a page load.
  final RxBool afFailed = false.obs;

  /// True while a high stress write runs.
  final RxBool stressSending = false.obs;

  /// True when the last high stress write failed or was not confirmed.
  final RxBool stressFailed = false.obs;

  /// Why the last high stress write failed; null when it gave no reason.
  final RxnString stressError = RxnString();

  /// Set when the strap holds another high stress value than was sent.
  final Rxn<StrapHealthUnconfirmed> stressUnconfirmed = Rxn();

  /// True while a connect from the offline banner runs.
  final RxBool connecting = false.obs;

  int _generation = 0;
  Map<StrapHealthSetting, int>? _failedDraft;
  Future<void>? _connectInFlight;
  Worker? _groupWorker;

  @override
  void onInit() {
    super.onInit();
    _groupWorker = ever(_settings.group, (group) {
      if (group != null) _absorb();
    });
    unawaited(load());
  }

  @override
  void onClose() {
    _groupWorker?.dispose();
    super.onClose();
  }

  /// Reads the strap settings. An older call never replaces a newer one's
  /// result.
  Future<void> load() async {
    final generation = ++_generation;
    afFailed.value = false;
    _clearStressFailure();
    status.value = LoadStatus.loading;
    try {
      await _settings.refresh();
      if (generation != _generation) return;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Heart-rate alerts read failed',
        tag: _logTag,
        error: error,
      );
      readError.value = _messageOf(error);
      status.value = LoadStatus.failed;
    }
  }

  /// Takes a new report from the strap. A draft value the owner has not
  /// edited follows it; an edited one stays.
  void _absorb() {
    final previous = held.value;
    final next = HrStrapSettings(
      high: _numberOf(StrapHealthSetting.highAlert),
      low: _numberOf(StrapHealthSetting.lowAlert),
      interval: _numberOf(StrapHealthSetting.interval),
      stressBuzz: switch (_numberOf(StrapHealthSetting.stressBuzz)) {
        null => null,
        final value => value != 0,
      },
      highChoices: _settings.choices(StrapHealthSetting.highAlert),
      lowChoices: _settings.choices(StrapHealthSetting.lowAlert),
      intervalChoices: _settings.choices(StrapHealthSetting.interval),
    );
    _follow(highBpm, previous?.high, next.high);
    _follow(lowBpm, previous?.low, next.low);
    _follow(interval, previous?.interval, next.interval);
    held.value = next;
    lastReadAt.value = _now();
    final notHeld = unconfirmed.value;
    if (!saving.value &&
        notHeld != null &&
        _numberOf(notHeld.setting) != notHeld.actual) {
      _clearSaveResult();
    }
    final stress = stressUnconfirmed.value;
    if (stress != null && _numberOf(stress.setting) != stress.actual) {
      _clearStressFailure();
    }
  }

  static void _follow(RxInt draft, int? previous, int? next) {
    if (next != null && (previous == null || draft.value == previous)) {
      draft.value = next;
    }
  }

  int? _numberOf(StrapHealthSetting setting) =>
      switch (_settings.reading(setting)) {
        StrapHealthNotReported() => null,
        StrapHealthOff() => 0,
        StrapHealthOn() => 1,
        StrapHealthAt(:final value) => value,
      };

  static String? _messageOf(Object error) =>
      error is StrapHealthSettingsFailure ? error.message : null;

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

  /// Writes the opposite of the strap's high stress switch at once.
  Future<void> toggleStress() async {
    final on = held.value?.stressBuzz;
    if (on == null || stressSending.value) return;
    stressSending.value = true;
    _clearStressFailure();
    try {
      final result = await _settings.setSwitch(
        StrapHealthSetting.stressBuzz,
        !on,
      );
      if (result.isNotEmpty) {
        stressUnconfirmed.value = result.first;
        stressFailed.value = true;
      }
    } catch (error) {
      AppLogger.instance.log(
        'High stress write failed',
        tag: _logTag,
        error: error,
      );
      stressError.value = _messageOf(error);
      stressFailed.value = true;
    } finally {
      stressSending.value = false;
    }
  }

  void _clearStressFailure() {
    stressFailed.value = false;
    stressError.value = null;
    stressUnconfirmed.value = null;
  }

  /// The state OpenPencil draws. The first match wins.
  StrapHrAlertsPageState get state {
    if (saving.value) return StrapHrAlertsPageState.saving;
    if (saveFailed.value) return StrapHrAlertsPageState.saveFailed;
    if (unconfirmed.value != null) return StrapHrAlertsPageState.notConfirmed;
    if (intervalSheetOpen.value) {
      return StrapHrAlertsPageState.measuringInterval;
    }
    if (saved.value) return StrapHrAlertsPageState.saved;
    final read = held.value;
    if (read != null && !strapConnected) {
      return StrapHrAlertsPageState.strapOffline;
    }
    if (status.value == LoadStatus.failed) {
      return StrapHrAlertsPageState.readFailed;
    }
    if (read == null) {
      return status.value == LoadStatus.loading
          ? StrapHrAlertsPageState.reading
          : StrapHrAlertsPageState.readFailed;
    }
    if (read.hasAlerts && !alertsOn) return StrapHrAlertsPageState.off;
    if (alertsOn && !alertsCanBuzz) {
      return StrapHrAlertsPageState.intervalTooSparse;
    }
    return StrapHrAlertsPageState.thresholds;
  }

  /// True when the strap has a live link.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The current time from the injected clock, for the read age.
  DateTime get now => _now();

  /// The high threshold to draw: the draft, or the last read while offline.
  int get high => strapConnected ? highBpm.value : held.value?.high ?? 0;

  /// The low threshold to draw: the draft, or the last read while offline.
  int get low => strapConnected ? lowBpm.value : held.value?.low ?? 0;

  /// The interval to draw: the draft, or the last read while offline.
  int get measuring =>
      strapConnected ? interval.value : held.value?.interval ?? 0;

  /// True when at least one alert threshold is set.
  bool get alertsOn => low > 0 || high > 0;

  /// False when the reported measuring interval stops the alerts.
  bool get alertsCanBuzz =>
      held.value?.interval == null ||
      StrapHealthSettingsService.allowsHrAlerts(measuring);

  /// The smallest and largest threshold the strap offers; null when it
  /// offers none.
  (int, int)? get band {
    final read = held.value;
    if (read == null) return null;
    final all = [...read.highChoices, ...read.lowChoices]..sort();
    return all.isEmpty ? null : (all.first, all.last);
  }

  /// Turns the low alert on, at the strap's first choice, or off.
  void setLowEnabled(bool on) =>
      _setEnabled(lowBpm, on, held.value?.lowChoices.firstOrNull);

  /// Turns the high alert on, at the strap's last choice, or off.
  void setHighEnabled(bool on) =>
      _setEnabled(highBpm, on, held.value?.highChoices.lastOrNull);

  void _setEnabled(RxInt draft, bool on, int? choice) {
    if (saving.value || (on && choice == null)) return;
    _clearSaveResult();
    draft.value = on ? choice! : 0;
  }

  /// Moves the low threshold to the next of the strap's choices.
  void stepLow(int direction) =>
      _step(lowBpm, held.value?.lowChoices, direction);

  /// Moves the high threshold to the next of the strap's choices.
  void stepHigh(int direction) =>
      _step(highBpm, held.value?.highChoices, direction);

  void _step(RxInt draft, List<int>? choices, int direction) {
    if (saving.value) return;
    int? next;
    for (final choice in choices ?? const <int>[]) {
      if ((choice - draft.value) * direction > 0 &&
          (next == null || (next - choice) * direction > 0)) {
        next = choice;
      }
    }
    if (next == null) return;
    _clearSaveResult();
    draft.value = next;
  }

  void _clearSaveResult() {
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    unconfirmed.value = null;
    _failedDraft = null;
  }

  /// Opens the measuring interval sheet.
  void openInterval() {
    saved.value = false;
    intervalSheetOpen.value = true;
  }

  /// Closes the measuring interval sheet.
  void closeInterval() => intervalSheetOpen.value = false;

  /// Picks the measuring interval the sheet draws. The strap write waits
  /// for Save, so this only changes the draft.
  void pickInterval(int value) {
    if (saving.value) return;
    _clearSaveResult();
    interval.value = value;
  }

  /// Saves the edited thresholds and interval to the strap in one message. A
  /// second call while one runs returns false at once and writes nothing.
  Future<bool> save() {
    final read = held.value;
    if (read == null) return Future<bool>.value(false);
    return _write({
      if (read.high != null && highBpm.value != read.high)
        StrapHealthSetting.highAlert: highBpm.value,
      if (read.low != null && lowBpm.value != read.low)
        StrapHealthSetting.lowAlert: lowBpm.value,
      if (read.interval != null &&
          (interval.value != read.interval || (alertsOn && !alertsCanBuzz)))
        StrapHealthSetting.interval: interval.value,
    });
  }

  /// Sends the failed or unconfirmed save again: the same draft.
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
      await runManualSyncPromptingBluetooth(_sync);
    } catch (error) {
      AppLogger.instance.log(
        'Heart-rate alerts connect failed',
        tag: _logTag,
        error: error,
      );
    }
    await load();
  }

  Future<bool> _write(Map<StrapHealthSetting, int> draft) async {
    if (saving.value) return false;
    saving.value = true;
    _clearSaveResult();
    try {
      final result = await _settings.setValues(draft);
      final read = held.value!;
      highBpm.value = read.high ?? 0;
      lowBpm.value = read.low ?? 0;
      interval.value = read.interval ?? 0;
      if (result.isEmpty) {
        saved.value = true;
        return true;
      }
      unconfirmed.value = result.first;
      _failedDraft = draft;
      return false;
    } catch (error) {
      AppLogger.instance.log(
        'Heart-rate alerts save failed',
        tag: _logTag,
        error: error,
      );
      saveError.value = _messageOf(error);
      saveFailed.value = true;
      _failedDraft = draft;
      return false;
    } finally {
      saving.value = false;
    }
  }
}
