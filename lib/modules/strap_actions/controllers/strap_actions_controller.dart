import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_actions_background.dart';
import 'package:heliolytics/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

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
  restartOutcomeUnknown,
  forgetFailed,
  linkFailed,
  connectFailed,
}

/// The Strap actions controller: disconnect, restart, forget, the background
/// link and an on-demand connect.
///
/// The link and the saved strap details come from the services in main.dart.
/// The background link comes from the `strap-actions-background` capability
/// until the phone has a real source, and is read only while it is shown.
/// [restart] writes General key `0x2D` once, through the restart service,
/// then waits for a new session.
class StrapActionsController extends GetxController {
  StrapActionsController({
    required BandSessionService band,
    required AuthKeyStorage auth,
    required StrapActionsBackgroundService background,
    required StrapRestartService restartService,
    required PhoneSettingsService phone,
    required SetupStateService setupState,
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
    int reconnectAttempts = 6,
    Duration reconnectDelay = const Duration(seconds: 10),
  }) : _band = band,
       _auth = auth,
       _background = background,
       _restartService = restartService,
       _phone = phone,
       _setupState = setupState,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed,
       _reconnectAttempts = reconnectAttempts,
       _reconnectDelay = reconnectDelay;

  final BandSessionService _band;
  final AuthKeyStorage _auth;
  final StrapActionsBackgroundService _background;
  final StrapRestartService _restartService;
  final PhoneSettingsService _phone;
  final SetupStateService _setupState;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final int _reconnectAttempts;
  final Duration _reconnectDelay;

  static const String _logTag = 'strap-actions';

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Future<void>? _loading;
  int _generation = 0;
  bool _dropSeen = false;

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

  /// True from a restart that may have happened until a new session is open.
  final RxBool restartReconnecting = false.obs;

  /// True when the strap reports General key `0x2D`, false when it does not;
  /// null until read.
  final RxnBool restartSupported = RxnBool();

  /// True when the last restart failed; the page shows the failed toast.
  final RxBool restartFailed = false.obs;

  /// True when the restart write went out and nothing answered; the page says
  /// the outcome is unknown and offers a refresh.
  final RxBool restartOutcomeUnknown = false.obs;

  /// True when the last disconnect failed.
  final RxBool disconnectFailed = false.obs;

  /// True when the last forget failed.
  final RxBool forgetFailed = false.obs;

  /// True when the last connect or link attempt failed.
  final RxBool connectFailed = false.obs;

  /// Why the last connect from the Connect button failed.
  final RxnString connectError = RxnString();

  /// True while a disconnect or forget runs.
  final RxBool writing = false.obs;

  /// True when the last read of the restart support failed.
  final RxBool probeFailed = false.obs;
  bool _probing = false;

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

  /// True after the user pressed Disconnect, until the next connect.
  bool get disconnectedByOwner => _band.disconnectedByOwner;

  /// True while a connection attempt runs.
  bool get connecting => _band.snapshot.value.isConnecting;

  /// True once the link attempt has spent its first try and is retrying.
  bool get retrying => _band.connectPhase.value == BandConnectPhase.retrying;

  /// Whether the page offers the background link. It stays off until the real
  /// link lands (WP-24); the service and its frames are kept for then. Tests
  /// turn it on to exercise those frames.
  static bool backgroundLinkShown = false;

  /// True when the phone cannot keep the background link.
  bool get backgroundUnsupported =>
      backgroundLinkShown && background.value?.supported == false;

  /// True when the background link is on.
  bool get backgroundLinked => background.value?.linked ?? false;

  /// The page state to show. Priority: the restart frames, then the reconnect
  /// attempt, then the background frames, then the not-connected banner, then
  /// the normal page. A dialog opens by a call, not by data.
  StrapActionsPageState get state {
    if (restarting.value) return StrapActionsPageState.restarting;
    if (restartReconnecting.value) return StrapActionsPageState.reconnecting;
    if (restartFailed.value) return StrapActionsPageState.restartFailed;
    if (connecting || retrying) return StrapActionsPageState.reconnecting;
    if (backgroundUnsupported) {
      return StrapActionsPageState.backgroundUnsupported;
    }
    if (!strapConnected) return StrapActionsPageState.strapNotConnected;
    if (backgroundLinkShown && background.value != null && !backgroundLinked) {
      return StrapActionsPageState.backgroundConnection;
    }
    return StrapActionsPageState.manage;
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
    _subscriptions.addAll([
      _band.snapshot.listen((snapshot) {
        if (!snapshot.isConnected) {
          _dropSeen = true;
          restartSupported.value = null;
        } else if (restartSupported.value == null) {
          unawaited(_probeRestart());
        }
        update();
      }),
      _band.batteryStatus.listen((_) => update()),
      _band.connectPhase.listen((_) => update()),
    ]);
  }

  /// Reads the strap label, battery, last sync, the shown background link and
  /// link state. A reply from an older load never replaces a newer one.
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
      final (identity, backgroundValue, _) = await (
        _readIdentity(),
        // Only sample data fills the background link, so a build that hides it
        // never reads it.
        backgroundLinkShown
            ? _background.fetch()
            : Future<StrapActionsBackground?>.value(),
        // The page's first build creates this controller; the probe takes the
        // strap lease, which rebuilds watchers, so it starts after the build.
        Future.microtask(_probeRestart),
      ).wait;
      // A reply from an older load never replaces a newer one.
      if (generation != _generation) return;
      strapLabel.value = identity.label;
      battery.value = identity.battery;
      lastSyncAt.value = identity.lastSyncAt;
      background.value = backgroundValue;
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

  /// Asks a connected strap whether it reports General key `0x2D`. A failed
  /// read leaves the answer unknown, which keeps Restart off. The link reports
  /// several changes while it opens, so a question in flight is not repeated.
  Future<void> _probeRestart() async {
    if (!strapConnected || _probing) return;
    _probing = true;
    probeFailed.value = false;
    try {
      restartSupported.value = await _restartService.reportsKey();
    } catch (error) {
      probeFailed.value = true;
      AppLogger.instance.log(
        'Strap restart support read failed',
        tag: _logTag,
        error: error,
      );
    } finally {
      _probing = false;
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
    // Cancel while reconnecting after a restart stops the reconnect.
    _reconnect++;
    restartReconnecting.value = false;
    update();
    disconnectFailed.value = false;
    notice.value = null;
    writing.value = true;
    try {
      await _band.disconnect();
    } catch (_) {
      disconnectFailed.value = true;
      notice.value = StrapActionsNotice.disconnectFailed;
    } finally {
      writing.value = false;
    }
  }

  /// Bumped by each reconnect and by Cancel, which ends the one running.
  int _reconnect = 0;

  /// Restarts the strap. A second tap while one runs returns the open call.
  ///
  /// Only a connected strap that reports General key `0x2D` is written to, and
  /// only once: a lost answer is never followed by a second write. A drop
  /// before the answer is a possible restart, so the page shows Reconnecting
  /// until a new session opens. A silent strap leaves the outcome unknown.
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
    restartFailed.value = false;
    restartOutcomeUnknown.value = false;
    notice.value = null;
    if (!strapConnected) {
      _restartFailed();
      return;
    }
    restarting.value = true;
    StrapRestartOutcome outcome;
    try {
      outcome = await _restartService.restart();
    } catch (error) {
      AppLogger.instance.log(
        'Strap restart failed',
        tag: _logTag,
        error: error,
      );
      outcome = StrapRestartOutcome.failed;
    } finally {
      restarting.value = false;
    }
    switch (outcome) {
      case StrapRestartOutcome.accepted:
      case StrapRestartOutcome.disconnected:
        await _awaitNewSession();
      case StrapRestartOutcome.noReply:
        restartFailed.value = true;
        restartOutcomeUnknown.value = true;
        notice.value = StrapActionsNotice.restartOutcomeUnknown;
      case StrapRestartOutcome.unsupported:
        restartSupported.value = false;
        _restartFailed();
      case StrapRestartOutcome.failed:
        _restartFailed();
    }
  }

  void _restartFailed() {
    restartFailed.value = true;
    notice.value = StrapActionsNotice.restartFailed;
  }

  /// Shows Reconnecting until the link has dropped and come back, opening it
  /// again while the strap boots. Never sends another restart.
  Future<void> _awaitNewSession() async {
    final reconnect = ++_reconnect;
    restartReconnecting.value = true;
    _dropSeen = !strapConnected;
    try {
      for (var attempt = 0; attempt < _reconnectAttempts; attempt++) {
        await _delay(_reconnectDelay);
        if (reconnect != _reconnect) return;
        if (_dropSeen && strapConnected) return;
        if (!_dropSeen) continue;
        try {
          await _openLink();
        } catch (error) {
          AppLogger.instance.log(
            'Strap reconnect after restart failed',
            tag: _logTag,
            error: error,
          );
        }
        if (strapConnected || reconnect != _reconnect) return;
      }
      connectFailed.value = true;
      notice.value = StrapActionsNotice.connectFailed;
    } finally {
      if (reconnect == _reconnect) restartReconnecting.value = false;
    }
  }

  /// Clears the restart messages and reads the strap again; the page then
  /// shows what the link actually is.
  Future<void> refreshAfterRestart() {
    restartFailed.value = false;
    restartOutcomeUnknown.value = false;
    notice.value = null;
    return load();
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
    writing.value = true;
    try {
      await _setupState.forgetStrap();
      strapLabel.value = _label(null, null);
      battery.value = null;
      lastSyncAt.value = null;
    } catch (_) {
      forgetFailed.value = true;
      notice.value = StrapActionsNotice.forgetFailed;
    } finally {
      writing.value = false;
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
    connectError.value = null;
    notice.value = null;
    try {
      connectError.value = (await _band.connectStrap())?.message;
    } catch (error) {
      AppLogger.instance.log(
        'Strap connect failed',
        tag: _logTag,
        error: error,
      );
      connectError.value = bandFailureMessage(BandFailure.unreachable);
    }
    if (connectError.value != null) {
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
