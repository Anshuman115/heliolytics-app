import 'dart:async';

import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/phone_alert_options.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';

/// The phone permission call buzz needs. Android tells a refusal for good
/// only in the answer to a request.
class PhoneAccess {
  const PhoneAccess();

  Future<SetupPermissionStatus> status() async =>
      _read(await Permission.phone.status);

  Future<SetupPermissionStatus> request() async =>
      _read(await Permission.phone.request());

  static SetupPermissionStatus _read(PermissionStatus status) =>
      status.isGranted
      ? SetupPermissionStatus.granted
      : status.isPermanentlyDenied || status.isRestricted
      ? SetupPermissionStatus.blocked
      : SetupPermissionStatus.askable;
}

/// The values Save sends, to tell an edited draft from a saved one.
typedef _Draft = (bool, String, String, CallBuzzLength?, bool, AppBuzzPreset?);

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

  /// The phone is offline; saving still works.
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
    required BandSessionService band,
    required VibrationPatternService patterns,
    required SetupPermissions permissions,
    required ConnectivityState connectivity,
    required BandAlertsService alerts,
    PhoneAccess phoneAccess = const PhoneAccess(),
  }) : _options = options,
       _alerts = alerts,
       _phoneAccess = phoneAccess,
       _band = band,
       _patterns = patterns,
       _permissions = permissions,
       _connectivity = connectivity;

  final PhoneAlertOptionsService _options;
  final BandSessionService _band;
  final VibrationPatternService _patterns;
  final SetupPermissions _permissions;
  final ConnectivityState _connectivity;
  final BandAlertsService _alerts;
  final PhoneAccess _phoneAccess;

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

  /// True once Android refused the phone permission for good.
  final RxBool phoneBlocked = false.obs;

  /// True while the call forwarding switch is being saved.
  final RxBool forwarding = false.obs;

  /// The draft as last read or saved.
  final Rxn<_Draft> _stored = Rxn<_Draft>();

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
    _alerts.start();
    unawaited(load());
  }

  /// Whether call buzz is on: the band alerts choice to forward calls.
  bool get forwardCalls => _alerts.alerts.value.config.forwardCalls;

  /// True once the saved call forwarding choice has been read.
  bool get forwardCallsReady => !_alerts.alerts.value.isLoading;

  _Draft get _draft => (
    quietOn.value,
    quietFrom.value,
    quietTo.value,
    callBuzz.value,
    callPulsed.value,
    appBuzz.value,
  );

  /// True while the draft differs from what was last read or saved.
  bool get dirty => _stored.value != null && _stored.value != _draft;

  /// Reads the options and the call access state.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    status.value = LoadStatus.loading;
    try {
      final read = await _options.load();
      if (generation != _loadGeneration) return;
      _applyDraft(read);
      _stored.value = _draft;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _loadGeneration) return;
      _log('options failed to load', error);
      status.value = LoadStatus.failed;
      return;
    }
    await refreshAccess();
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

  /// Reads the phone permission again. A plain read cannot tell a refusal for
  /// good from a first one, so only a grant clears that.
  Future<void> refreshAccess() async {
    try {
      switch (await _phoneAccess.status()) {
        case SetupPermissionStatus.granted:
          phoneBlocked.value = false;
        case SetupPermissionStatus.blocked:
          phoneBlocked.value = true;
        case SetupPermissionStatus.askable:
          break;
      }
    } catch (error) {
      _log('phone access state failed', error);
    }
  }

  /// Turns call buzz on or off. Turning it on asks for the phone permission,
  /// and opens the app's settings when Android will not ask again.
  Future<void> setForwardCalls(bool on) async {
    if (forwarding.value) return;
    forwarding.value = true;
    _clearReports();
    try {
      if (on && await _phoneAccess.status() != SetupPermissionStatus.granted) {
        final answer = await _phoneAccess.request();
        phoneBlocked.value = answer == SetupPermissionStatus.blocked;
        if (phoneBlocked.value) await openSettings();
      }
      await _alerts.setForwardCalls(on);
    } catch (error) {
      saveFailed.value = true;
      _log('call forwarding save failed', error);
    } finally {
      forwarding.value = false;
    }
  }

  /// The page state OpenPencil names, in the documented priority order.
  PhoneAlertPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return PhoneAlertPageState.loading;
      case LoadStatus.failed:
        return PhoneAlertPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (phoneBlocked.value && forwardCalls) {
      return PhoneAlertPageState.phoneAccessBlocked;
    }
    if (buzzFailed.value) return PhoneAlertPageState.buzzFailed;
    if (saved.value) return PhoneAlertPageState.saved;
    if (saveFailed.value) return PhoneAlertPageState.saveFailed;
    if (_connectivity.offline.value) return PhoneAlertPageState.offline;
    if (sameStartAndEnd) return PhoneAlertPageState.quietWindowInvalid;
    return PhoneAlertPageState.editing;
  }

  /// The quiet length in minutes from [quietFrom] to [quietTo], wrapping past
  /// midnight; zero when either time is unreadable or they are equal.
  int get quietMinutes {
    final from = QuietHours.minutesOf(quietFrom.value);
    final to = QuietHours.minutesOf(quietTo.value);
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
    final from = QuietHours.minutesOf(quietFrom.value);
    final to = QuietHours.minutesOf(quietTo.value);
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

  /// The pattern [preset] buzzes; null when the steps are not a valid pattern.
  VibrationPattern? patternFor(AppBuzzPreset preset) =>
      options.value?.appBuzz?.patternFor(preset);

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

  /// Sets whether quiet hours quiet calls too, and saves it at once.
  Future<void> setCallsToo(bool value) {
    if (callsToo.value == value) return Future.value();
    callsToo.value = value;
    _clearReports();
    return _saving(() async {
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
    final sent = _draft;
    final call = _saving(() async {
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
          appBuzz: AppBuzz(preset: appBuzz.value?.wireName),
        ),
      );
      _stored.value = sent;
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
      await Future<void>.delayed(pattern.playTime);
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

  /// Opens the phone's settings for the blocked phone permission.
  Future<void> openSettings() async {
    try {
      await _permissions.openSettings();
    } catch (error) {
      _log('open settings failed', error);
    }
  }
}
