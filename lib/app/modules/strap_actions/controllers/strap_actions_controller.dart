import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/strap_actions_background.dart';
import 'package:heliolytics/app/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

/// The Strap actions page states OpenPencil draws: the three confirm dialogs, the
/// reconnect attempt, and the frames the page itself shows.
enum StrapActionsPageState {
  disconnectConfirm,
  restartConfirm,
  forgetConfirm,
  reconnecting,
  backgroundConnection,
  manage,
  strapNotConnected,
  restarting,
  restartFailed,
  backgroundUnsupported,
}

/// Why the last write on the page failed; the view turns it into a toast.
enum StrapActionsNotice {
  disconnectFailed,
  restartFailed,
  forgetFailed,
  linkFailed,
  connectFailed,
}

/// The Strap actions controller: disconnect, restart, forget, the background
/// link and an on-demand connect.
///
/// The link and the saved strap details come from the services in main.dart.
/// The background link and the reconnect count come from the
/// `strap-actions-background` capability until the phone has a real source.
/// The app has no strap restart command, so [restart] sends nothing to the
/// strap: it reads the `strap-restart` capability, then reconnects.
class StrapActionsController extends GetxController {
  StrapActionsController({
    required BandSessionService band,
    required AuthKeyStorage auth,
    required StrapActionsBackgroundService background,
    required StrapRestartService restartService,
    required PhoneSettingsService phone,
    required SetupStateService setupState,
    DateTime Function()? now,
  }) : _band = band,
       _auth = auth,
       _background = background,
       _restartService = restartService,
       _phone = phone,
       _setupState = setupState,
       _now = now ?? DateTime.now;

  final BandSessionService _band;
  final AuthKeyStorage _auth;
  final StrapActionsBackgroundService _background;
  final StrapRestartService _restartService;
  final PhoneSettingsService _phone;
  final SetupStateService _setupState;
  final DateTime Function() _now;

  static const String _logTag = 'strap-actions';

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Future<void>? _loading;
  int _generation = 0;

  Future<void>? _disconnectInFlight;
  Future<void>? _restartInFlight;
  Future<void>? _forgetInFlight;
  Future<void>? _backgroundInFlight;
  Future<void>? _connectInFlight;
  Future<void>? _batterySettingsInFlight;

  /// The last read state of the page data.
  final Rx<LoadStatus> status = Rx(LoadStatus.loading);

  /// The background link setting and the reconnect count; null before the
  /// first read.
  final Rxn<StrapActionsBackground> background = Rxn<StrapActionsBackground>();

  /// The saved strap label, `HELIO ..A3F2`.
  final RxString strapLabel = ''.obs;

  /// The last battery the strap reported.
  final RxnInt battery = RxnInt();

  /// When the last sync finished; null before the first one.
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();

  /// True from the tap on Restart until the strap is reconnected.
  final RxBool restarting = false.obs;

  /// How long the last restart takes, in seconds; null until the restart
  /// capability has answered.
  final RxnInt restartBackInSeconds = RxnInt();

  /// True when the last restart failed; the page shows the failed toast.
  final RxBool restartFailed = false.obs;

  /// True when the last disconnect failed.
  final RxBool disconnectFailed = false.obs;

  /// True when the last forget failed.
  final RxBool forgetFailed = false.obs;

  /// True when the last connect or link attempt failed.
  final RxBool connectFailed = false.obs;

  /// The last write notice; the view shows it once and calls [clearNotice].
  final Rxn<StrapActionsNotice> notice = Rxn<StrapActionsNotice>();

  /// Which dialog the page shows, or null for none.
  final Rxn<StrapActionsPageState> dialog = Rxn<StrapActionsPageState>();

  /// Completes when the first [load] finishes; tests use it.
  Future<void> get loaded => _loading ?? Future<void>.value();

  /// The last battery reading on screen, live while the link has one.
  int? get batteryPercent => _band.batteryStatus.value?.level ?? battery.value;

  /// True while the strap is charging.
  bool get charging => _band.batteryStatus.value?.isCharging ?? false;

  /// How long ago the last sync finished.
  Duration? get sinceLastSync {
    final at = lastSyncAt.value;
    if (at == null) return null;
    final elapsed = _now().toUtc().difference(at.toUtc());
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// True while the link is open.
  bool get strapConnected => _band.snapshot.value.isConnected;

  /// True while a connection attempt runs.
  bool get connecting => _band.snapshot.value.isConnecting;

  /// True once the link attempt has spent its first try and is retrying.
  bool get retrying => _band.connectPhase.value == BandConnectPhase.retrying;

  /// True when the phone cannot keep the background link.
  bool get backgroundUnsupported => background.value?.supported == false;

  /// True when the background link is on.
  bool get backgroundLinked => background.value?.linked ?? false;

  /// The page state to show. Priority: the restart frames, then the reconnect
  /// attempt, then the background frames, then the not-connected banner, then
  /// the normal page. A dialog opens by a call, not by data.
  StrapActionsPageState get state {
    if (restarting.value) return StrapActionsPageState.restarting;
    if (restartFailed.value) return StrapActionsPageState.restartFailed;
    if (connecting || retrying) return StrapActionsPageState.reconnecting;
    if (backgroundUnsupported) {
      return StrapActionsPageState.backgroundUnsupported;
    }
    if (!strapConnected) return StrapActionsPageState.strapNotConnected;
    if (background.value != null && !backgroundLinked) {
      return StrapActionsPageState.backgroundConnection;
    }
    return StrapActionsPageState.manage;
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
    _subscriptions.addAll([
      _band.snapshot.listen((_) => update()),
      _band.batteryStatus.listen((_) => update()),
      _band.connectPhase.listen((_) => update()),
    ]);
  }

  /// Reads the strap label, battery, last sync, background link and link
  /// state. A reply from an older load never replaces a newer one.
  Future<void> load() {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    late final Future<void> call;
    call = _load(generation).whenComplete(() {
      if (identical(_loading, call)) _loading = null;
    });
    _loading = call;
    return call;
  }

  Future<void> _load(int generation) async {
    try {
      final (identity, backgroundValue, backIn) = await (
        _readIdentity(),
        _background.fetch(),
        _readRestartTime(),
      ).wait;
      // A reply from an older load never replaces a newer one.
      if (generation != _generation) return;
      strapLabel.value = identity.label;
      battery.value = identity.battery;
      lastSyncAt.value = identity.lastSyncAt;
      background.value = backgroundValue;
      if (backIn != null) restartBackInSeconds.value = backIn;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Strap actions read failed',
        tag: _logTag,
        error: error,
      );
      // The fields keep their last values; the page shows them again.
      status.value = LoadStatus.failed;
    }
    update();
  }

  /// How long a restart takes, from the restart capability; null when the
  /// read fails, so the page leaves the time out and still loads.
  Future<int?> _readRestartTime() async {
    try {
      return (await _restartService.read()).backInSeconds;
    } catch (error) {
      AppLogger.instance.log(
        'Strap restart time read failed',
        tag: _logTag,
        error: error,
      );
      return null;
    }
  }

  Future<({String label, int? battery, DateTime? lastSyncAt})>
  _readIdentity() async {
    final name = await _band.savedStrapName();
    final mac = await _band.savedStrapMac();
    final level = await _band.savedBattery();
    final last = await _auth.readLastFetchAt();
    return (label: _label(name, mac), battery: level, lastSyncAt: last);
  }

  /// `HELIO ..A3F2`, from the saved name and the last four MAC digits.
  static String _label(String? name, String? mac) {
    final hex = (mac ?? '')
        .replaceAll(':', '')
        .replaceAll('-', '')
        .replaceAll(' ', '')
        .toUpperCase();
    final suffix = hex.length >= 4 ? hex.substring(hex.length - 4) : hex;
    final shown = (name ?? '').trim();
    if (shown.isEmpty) return suffix.isEmpty ? '..' : '..$suffix';
    return suffix.isEmpty ? shown : '$shown ..$suffix';
  }

  void clearNotice() => notice.value = null;

  void openDisconnectConfirm() =>
      dialog.value = StrapActionsPageState.disconnectConfirm;

  void openRestartConfirm() =>
      dialog.value = StrapActionsPageState.restartConfirm;

  void openForgetConfirm() =>
      dialog.value = StrapActionsPageState.forgetConfirm;

  void closeDialog() => dialog.value = null;

  /// Stops the link and any attempt. A second tap while one runs returns the
  /// open call. A failure keeps the link as it was and sets
  /// [disconnectFailed]; the retry is this call again.
  Future<void> disconnect() {
    final open = _disconnectInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _disconnect().whenComplete(() {
      if (identical(_disconnectInFlight, call)) _disconnectInFlight = null;
    });
    _disconnectInFlight = call;
    return call;
  }

  Future<void> _disconnect() async {
    disconnectFailed.value = false;
    notice.value = null;
    try {
      await _band.disconnect();
    } catch (_) {
      disconnectFailed.value = true;
      notice.value = StrapActionsNotice.disconnectFailed;
    }
  }

  /// Restarts the strap. A second tap while one runs returns the open call.
  ///
  /// The app has no strap restart command, so nothing is sent to the strap:
  /// the restart capability answers, then the link is opened again the way
  /// [connect] opens it. A failure of either step keeps the page on the failed
  /// frame and sets [restartFailed]. Retry is this call again.
  Future<void> restart() {
    final open = _restartInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _restart().whenComplete(() {
      if (identical(_restartInFlight, call)) _restartInFlight = null;
    });
    _restartInFlight = call;
    return call;
  }

  Future<void> _restart() async {
    restarting.value = true;
    restartFailed.value = false;
    notice.value = null;
    try {
      final found = await _restartService.restart();
      restartBackInSeconds.value = found.backInSeconds;
      await _openLink();
    } catch (error) {
      AppLogger.instance.log(
        'Strap restart failed',
        tag: _logTag,
        error: error,
      );
      restartFailed.value = true;
      notice.value = StrapActionsNotice.restartFailed;
    } finally {
      restarting.value = false;
    }
  }

  /// Removes the strap's key, address and name from this phone. A second tap
  /// while one runs returns the open call. A failure keeps the saved details
  /// and sets [forgetFailed]; the retry is this call again.
  Future<void> forget() {
    final open = _forgetInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _forget().whenComplete(() {
      if (identical(_forgetInFlight, call)) _forgetInFlight = null;
    });
    _forgetInFlight = call;
    return call;
  }

  Future<void> _forget() async {
    forgetFailed.value = false;
    notice.value = null;
    try {
      await _setupState.forgetStrap();
      strapLabel.value = _label(null, null);
      battery.value = null;
      lastSyncAt.value = null;
    } catch (_) {
      forgetFailed.value = true;
      notice.value = StrapActionsNotice.forgetFailed;
    }
  }

  /// Turns the background link on or off. A second tap while one runs returns
  /// the open call. A failure keeps the old value and sets [linkFailed].
  Future<void> setBackgroundLinked(bool on) {
    final open = _backgroundInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _setBackgroundLinked(on).whenComplete(() {
      if (identical(_backgroundInFlight, call)) _backgroundInFlight = null;
    });
    _backgroundInFlight = call;
    return call;
  }

  Future<void> _setBackgroundLinked(bool on) async {
    notice.value = null;
    try {
      background.value = await _background.setLinked(on);
    } catch (_) {
      notice.value = StrapActionsNotice.linkFailed;
    }
  }

  /// Connects on demand, one attempt through the session service. A second tap
  /// while one runs returns the open call. A failure sets [connectFailed];
  /// the retry is this call again.
  Future<void> connect() {
    final open = _connectInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _connect().whenComplete(() {
      if (identical(_connectInFlight, call)) _connectInFlight = null;
    });
    _connectInFlight = call;
    return call;
  }

  Future<void> _connect() async {
    connectFailed.value = false;
    notice.value = null;
    try {
      await _openLink();
    } catch (error) {
      AppLogger.instance.log(
        'Strap connect failed',
        tag: _logTag,
        error: error,
      );
      connectFailed.value = true;
      notice.value = StrapActionsNotice.connectFailed;
    }
  }

  /// Opens the phone's battery optimisation settings. A second tap while one
  /// runs returns the open call. A failure is logged and nothing is drawn.
  Future<void> openBatterySettings() {
    final open = _batterySettingsInFlight;
    if (open != null) return open;
    late final Future<void> call;
    call = _openBatterySettings().whenComplete(() {
      if (identical(_batterySettingsInFlight, call)) {
        _batterySettingsInFlight = null;
      }
    });
    _batterySettingsInFlight = call;
    return call;
  }

  Future<void> _openBatterySettings() async {
    try {
      await _phone.openBatteryOptimisation();
    } catch (error) {
      AppLogger.instance.log(
        'Battery settings did not open',
        tag: _logTag,
        error: error,
      );
    }
  }

  /// One connection attempt through the session service.
  Future<void> _openLink() async {
    final lease = await _band.open(BandSessionOp.sync);
    lease.release();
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
