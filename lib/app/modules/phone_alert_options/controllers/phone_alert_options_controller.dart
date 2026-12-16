import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';

/// The Phone alert options states OpenPencil draws, in priority order.
enum PhoneAlertPageState {
  /// The options read has not answered yet.
  loading,

  /// The options read failed and nothing is shown.
  failed,

  /// The phone blocks call access and will not ask again.
  phoneAccessBlocked,

  /// Quiet hours are on but start equals end, so OpenPencil warns and Save is dim.
  quietWindowInvalid,

  /// The options are shown and editable.
  editing,

  /// The quiet hours save landed.
  saved,

  /// The last save failed and still holds the owner's edits.
  saveFailed,

  /// The phone is offline; a save waits until it is back.
  offline,

  /// The strap buzz test or pattern write failed.
  buzzFailed,
}

/// Strap › Phone alert options: quiet hours, the calls switch, the call buzz
/// length and the app buzz pattern.
///
/// The page state priority is: loading, failed, phone access blocked, buzz
/// failed (a transient report of the last strap write), saved (the transient
/// report of the last save), save failed, offline, invalid window, editing.
/// Blocked only wins while the phone will not ask for call access again; the
/// read's state wins over every edit because there is nothing to edit yet.
class PhoneAlertOptionsController extends GetxController {
  PhoneAlertOptionsController({
    required PhoneAlertOptionsService options,
    required BandAlertsService alerts,
    required BandSessionService band,
    required VibrationPatternService patterns,
    required SetupPermissions permissions,
    required ConnectivityState connectivity,
  }) : _options = options,
       _alerts = alerts,
       _band = band,
       _patterns = patterns,
       _permissions = permissions,
       _connectivity = connectivity;

  final PhoneAlertOptionsService _options;
  final BandAlertsService _alerts;
  final BandSessionService _band;
  final VibrationPatternService _patterns;
  final SetupPermissions _permissions;
  final ConnectivityState _connectivity;

  /// The options read's state.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The defaults with saved choices applied.
  final Rxn<PhoneAlertOptions> options = Rxn<PhoneAlertOptions>();

  /// The quiet window the owner is editing, as local `HH:MM`.
  final RxString quietFrom = ''.obs;
  final RxString quietTo = ''.obs;

  /// True while the quiet hours switch is on in the draft.
  final RxBool quietOn = false.obs;

  /// True while calls are quieted too in the draft.
  final RxBool callsToo = false.obs;

  /// The call buzz length in the draft.
  final Rxn<CallBuzzLength> callBuzz = Rxn<CallBuzzLength>();

  /// The app buzz preset in the draft.
  final Rxn<AppBuzzPreset> appBuzz = Rxn<AppBuzzPreset>();

  /// True for a pulsed call buzz, false for steady.
  final RxBool callPulsed = true.obs;

  /// True while the phone still allows the call access prompt.
  final RxBool phoneAccessAskable = true.obs;

  /// True after the quiet hours save landed, until the next edit.
  final RxBool saved = false.obs;

  /// True after the last save failed, until the next save or edit.
  final RxBool saveFailed = false.obs;

  /// True after the last strap write failed, until the next write.
  final RxBool buzzFailed = false.obs;

  /// True while a save runs.
  final RxBool saving = false.obs;

  /// True while a test buzz runs.
  final RxBool testing = false.obs;

  /// Guard for the load: a reply from an older load publishes nothing.
  int _loadGeneration = 0;

  /// Guard for saves: a save that was replaced by a newer one is dropped.
  int _saveGeneration = 0;

  /// Guard for test buzzes: a test that was replaced by a newer one is
  /// dropped.
  int _testGeneration = 0;

  Future<void>? _saveInFlight;
  Future<void>? _testInFlight;

  void _log(String message, [Object? error]) =>
      AppLogger.instance.log(message, tag: 'phone_alert_options', error: error);

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the options, the call access state and the current call pattern.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    status.value = LoadStatus.loading;
    try {
      final read = await _options.load();
      if (generation != _loadGeneration) return;
      _applyDraft(read);
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _loadGeneration) return;
      _log('options failed to load', error);
      status.value = LoadStatus.failed;
      return;
    }
    final askable = await _readPhoneAccess();
    if (generation != _loadGeneration) return;
    phoneAccessAskable.value = askable;
  }

  void _applyDraft(PhoneAlertOptions read) {
    options.value = read;
    quietFrom.value = read.quietHours?.from ?? '';
    quietTo.value = read.quietHours?.to ?? '';
    quietOn.value = read.quietHours?.enabled ?? false;
    callsToo.value = read.callsToo ?? false;
    callBuzz.value = CallBuzzLength.tryFromWireName(read.callBuzz?.length);
    callPulsed.value = read.callBuzz?.pulsed ?? true;
    appBuzz.value = AppBuzzPreset.tryFromWireName(read.appBuzz?.preset);
  }

  /// True when the phone allows the call access prompt or already has it.
  Future<bool> _readPhoneAccess() async {
    try {
      final nearby = await _permissions.nearbyStatus();
      return nearby != SetupPermissionStatus.blocked;
    } catch (error) {
      _log('call access state failed', error);
      return true;
    }
  }

  /// The page state OpenPencil names, in the documented priority order.
  PhoneAlertPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return PhoneAlertPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return PhoneAlertPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (!phoneAccessAskable.value) {
      return PhoneAlertPageState.phoneAccessBlocked;
    }
    if (buzzFailed.value) return PhoneAlertPageState.buzzFailed;
    if (saved.value) return PhoneAlertPageState.saved;
    if (saveFailed.value) return PhoneAlertPageState.saveFailed;
    if (_connectivity.offline.value) return PhoneAlertPageState.offline;
    if (sameStartAndEnd) return PhoneAlertPageState.quietWindowInvalid;
    return PhoneAlertPageState.editing;
  }

  /// Minutes from midnight for a local `HH:MM`, or null when it is not one.
  static int? minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// The quiet length in minutes from [quietFrom] to [quietTo], wrapping past
  /// midnight; zero when either time is unreadable or they are equal.
  int get quietMinutes {
    final from = minutesOf(quietFrom.value);
    final to = minutesOf(quietTo.value);
    if (from == null || to == null) return 0;
    final span = (to - from) % (24 * 60);
    return span;
  }

  /// True when the window is on but start equals end, which OpenPencil warns about.
  bool get sameStartAndEnd =>
      quietOn.value &&
      quietFrom.value.isNotEmpty &&
      quietFrom.value == quietTo.value;

  /// True when the save may run: quiet hours on needs a real window.
  bool get canSave => !sameStartAndEnd;

  /// The 24 hour dots, [on] for the hours inside the quiet range.
  List<bool> get quietHourDots {
    final from = minutesOf(quietFrom.value);
    final to = minutesOf(quietTo.value);
    if (!quietOn.value || from == null || to == null || from == to) {
      return List<bool>.filled(24, false);
    }
    final startHour = from ~/ 60;
    final endHour = to ~/ 60;
    return [
      for (var hour = 0; hour < 24; hour++)
        startHour < endHour
            ? hour >= startHour && hour < endHour
            : hour >= startHour || hour < endHour,
    ];
  }

  /// The pattern for [preset] from the capability steps; the custom steps
  /// when it is custom. Null when the steps are not a valid pattern.
  VibrationPattern? patternFor(AppBuzzPreset preset) {
    if (preset == AppBuzzPreset.custom) {
      final on = options.value?.appBuzz?.customOnMs;
      final off = options.value?.appBuzz?.customOffMs;
      if (on == null || off == null) return null;
      return VibrationPattern.tryFrom([on, off]);
    }
    final steps = options.value?.appBuzz?.presets?[preset.wireName];
    if (steps == null) return null;
    return VibrationPattern.forBuzz(steps);
  }

  /// The pattern the test now button buzzes.
  VibrationPattern? get testPattern {
    final preset = appBuzz.value;
    return preset == null ? null : patternFor(preset);
  }

  /// Turns quiet hours on or off in the draft.
  void setQuietOn(bool value) {
    quietOn.value = value;
    _clearReports();
  }

  /// Sets the start time in the draft.
  void setQuietFrom(String hhmm) {
    quietFrom.value = hhmm;
    _clearReports();
  }

  /// Sets the end time in the draft.
  void setQuietTo(String hhmm) {
    quietTo.value = hhmm;
    _clearReports();
  }

  /// Turns the calls switch on or off, saving it to band alerts.
  Future<void> setCallsToo(bool value) {
    if (callsToo.value == value) return Future.value();
    callsToo.value = value;
    _clearReports();
    return _saving(() async {
      await _alerts.setForwardCalls(value);
      await _options.save(PhoneAlertOptions(callsToo: value));
    });
  }

  /// Picks the call buzz length in the draft.
  void setCallBuzz(CallBuzzLength length) {
    callBuzz.value = length;
    _clearReports();
  }

  /// Picks the call buzz style in the draft.
  void setCallPulsed(bool value) {
    callPulsed.value = value;
    _clearReports();
  }

  /// Picks the app buzz preset in the draft.
  void setAppBuzz(AppBuzzPreset preset) {
    appBuzz.value = preset;
    _clearReports();
  }

  /// Saves the draft. A second tap while one runs returns the open save.
  ///
  /// Quiet hours and the buzz choices go to [PhoneAlertOptionsService]; the
  /// calls switch is saved by [setCallsToo]. A failure keeps the draft and
  /// sets [saveFailed], and the retry button calls this again with the same
  /// draft.
  Future<void> save() {
    final open = _saveInFlight;
    if (open != null) return open;
    if (!canSave) return Future.value();
    final call = _saving(() async {
      final preset = appBuzz.value;
      final pattern = preset == null ? null : patternFor(preset);
      await _options.save(
        PhoneAlertOptions(
          quietHours: QuietHours(
            enabled: quietOn.value,
            from: quietFrom.value,
            to: quietTo.value,
          ),
          callBuzz: CallBuzz(
            length: callBuzz.value?.wireName,
            pulsed: callPulsed.value,
          ),
          appBuzz: AppBuzz(preset: preset?.wireName),
        ),
      );
      if (pattern != null) {
        await _alerts.callPattern.setPattern(pattern);
      }
    });
    _saveInFlight = call.whenComplete(() => _saveInFlight = null);
    return _saveInFlight!;
  }

  /// Writes [quietOn]'s window as the strap's app alert pattern and buzzes it
  /// once, so the owner hears the choice. A second tap while one runs returns
  /// the open test.
  Future<void> testNow() {
    final open = _testInFlight;
    if (open != null) return open;
    final pattern = testPattern;
    if (pattern == null) return Future.value();
    final generation = ++_testGeneration;
    testing.value = true;
    buzzFailed.value = false;
    final call = _buzz(pattern).whenComplete(() {
      if (generation != _testGeneration) return;
      testing.value = false;
    });
    _testInFlight = call.whenComplete(() => _testInFlight = null);
    return _testInFlight!;
  }

  Future<void> _buzz(VibrationPattern pattern) async {
    if (!_band.snapshot.value.isConnected) {
      buzzFailed.value = true;
      _log('test buzz without a strap');
      return;
    }
    try {
      await _band.withLink<void>(BandSessionOp.motorProof, (link) async {
        await _patterns.buzz(
          link,
          slot: VibrationSlot.appAlerts,
          pattern: pattern,
        );
      });
    } catch (error) {
      buzzFailed.value = true;
      _log('test buzz failed', error);
    }
  }

  /// Runs [write] with the save guards: one at a time, and a failure sets
  /// [saveFailed] and keeps the draft.
  Future<void> _saving(Future<void> Function() write) async {
    if (saving.value) return;
    final generation = ++_saveGeneration;
    saving.value = true;
    saved.value = false;
    saveFailed.value = false;
    try {
      await write();
      if (generation != _saveGeneration) return;
      saved.value = true;
    } catch (error) {
      if (generation != _saveGeneration) return;
      saveFailed.value = true;
      _log('options save failed', error);
    } finally {
      if (generation == _saveGeneration) saving.value = false;
    }
  }

  /// Clears the transient save and buzz reports on the next edit.
  void _clearReports() {
    saved.value = false;
    saveFailed.value = false;
    buzzFailed.value = false;
  }

  /// Opens the phone's settings for the blocked call access.
  Future<void> openSettings() async {
    try {
      await _permissions.openSettings();
    } catch (error) {
      _log('open settings failed', error);
    }
  }

  /// Asks the phone for call access once more and rereads its answer.
  Future<void> requestAccess() async {
    try {
      await _permissions.requestNearby();
    } catch (error) {
      _log('call access request failed', error);
    }
    phoneAccessAskable.value = await _readPhoneAccess();
  }
}
