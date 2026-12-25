import 'dart:async';

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:get/get.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/strap_live_activity.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_lock.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// The strap link cannot be used now; [message] is user-facing. [failure] is
/// null when another operation holds the strap; [heldBy] then names it.
class BandUnavailable implements Exception {
  const BandUnavailable(this.message, {this.failure, this.heldBy});

  final String message;
  final BandFailure? failure;
  final BandSessionOp? heldBy;

  @override
  String toString() => message;
}

/// One operation's use of the connected strap link. Release it exactly once.
class BandLease {
  BandLease._(this.op, this.link, this._release);

  final BandSessionOp op;
  final BandLink link;
  final void Function() _release;
  bool _released = false;

  /// Runs [callback] if the strap link drops while this lease is held.
  void onLost(void Function() callback) {
    unawaited(
      link.lost.then((_) {
        if (!_released) callback();
      }),
    );
  }

  void release() {
    if (_released) return;
    _released = true;
    _release();
  }
}

/// One standing request for the strap, see [BandSessionService.waitForStrap].
class _StrapWait {
  _StrapWait(this.log);

  final void Function(String) log;
  final done = Completer<bool>();
  final startedAt = DateTime.now();
  late final StreamSubscription<BandRadioState> radio;

  /// True while this wait owns the transport's current connection attempt.
  bool armed = false;

  /// True while Bluetooth is off; its ready event arms the wait again.
  bool radioOff = false;

  /// Completes when the armed attempt has its result or was cancelled.
  Completer<void>? attempt;

  void endAttempt() {
    attempt?.complete();
    attempt = null;
  }

  int get seconds => DateTime.now().difference(startedAt).inSeconds;
}

final _macPattern = RegExp(r'^[0-9A-F]{2}(:[0-9A-F]{2}){5}$');

const String strapDisconnectedMessage =
    'Strap is disconnected. Connect to use it.';

class BandSessionService extends GetxService {
  BandSessionService({
    required BandSession session,
    required AuthKeyStorage auth,
    required BandRadio radio,
    required BandScanner scanner,
  }) : _session = session,
       _auth = auth,
       _radio = radio,
       _scanner = scanner {
    _session.onPhase = (phase) => connectPhase.value = phase;
  }

  final BandSession _session;
  final AuthKeyStorage _auth;
  final BandRadio _radio;
  final BandScanner _scanner;

  /// How far the running connection attempt has got; null while none runs,
  /// which includes a [waitForStrap] whose strap is not back yet.
  final Rx<BandConnectPhase?> connectPhase = Rx<BandConnectPhase?>(null);
  Future<BandLink>? _connecting;

  /// Whether the app is in the foreground; the Bluetooth-on wait runs only
  /// there.
  bool _foreground = true;

  /// Set when the strap rejected the auth key. Automatic connects wait for a
  /// new pairing; a user operation still tries.
  bool _keyRejected = false;

  /// Armed while Bluetooth is off: one connect when it comes back on.
  StreamSubscription<BandRadioState>? _bluetoothOnWait;

  _StrapWait? _strapWait;

  /// True after the owner's disconnect, also from an earlier run of the app,
  /// until [endOwnerHold]. Nothing connects or waits for the strap meanwhile.
  bool get disconnectedByOwner => _auth.ownerHold;

  /// The owner asked something of the strap by hand, so it may connect again.
  void endOwnerHold() => unawaited(_auth.saveConnectHold(false));

  /// True after the owner's disconnect or a rejected key, also from an earlier
  /// run of the app: a background start must not connect the strap.
  Future<bool> isConnectHeld() => _auth.isConnectHeld();

  /// Set while the background link is on: a link that is idle when the app
  /// leaves the screen, or that drops after that, is waited for.
  bool keepLinkedInBackground = false;

  static void _log(String message) =>
      AppLogger.instance.log(message, tag: 'strap');

  /// Set when the last attempt reached the strap and its setup failed. The
  /// strap is in range, so a low-power connect would repeat the failure at
  /// once; [waitForStrap] holds until a later attempt or Bluetooth turning
  /// off clears this.
  bool _setupFailedInRange = false;

  /// Discovery windows now open. A waiting connect would take the strap off
  /// the air, so it stands aside for them.
  int _scans = 0;

  /// True while automatic connects must not run (the auth key was rejected).
  bool get automaticConnectBlocked => _keyRejected;

  /// Bumped by every new attempt and every invalidation. An attempt whose
  /// number is no longer current is stale: it publishes nothing.
  int _generation = 0;

  /// Callers waiting for one operation to release the link, each completed
  /// when it does or after its own timeout.
  final List<Completer<void>> _opWaiters = <Completer<void>>[];

  /// Completes when the operation now talking to the strap is done; null
  /// while none is.
  Future<void>? _turn;

  /// What the current link was connected with, so a re-pair is not served by
  /// a link to the old strap.
  ({BandLink link, String mac, Uint8List key})? _binding;

  final Rx<BandSessionSnapshot> snapshot = Rx<BandSessionSnapshot>(
    const BandSessionSnapshot(),
  );

  /// Latest battery status reported by the connected strap on 0x0029.
  final Rxn<StrapBatteryStatus> batteryStatus = Rxn<StrapBatteryStatus>();

  /// Latest today's live-activity totals reported by the strap on 0x0016.
  final Rxn<StrapLiveActivity> liveActivity = Rxn<StrapLiveActivity>();

  BandLink? _liveActivityNotifyingLink;

  final StreamController<void> _alarmsChanged =
      StreamController<void>.broadcast();

  /// One event each time the strap pushes that its alarm list changed.
  Stream<void> get alarmsChanged => _alarmsChanged.stream;

  final StreamController<Uint8List> _settingsPushes =
      StreamController<Uint8List>.broadcast();

  /// Unsolicited `04` settings messages from the connected strap.
  Stream<Uint8List> get settingsPushes => _settingsPushes.stream;

  final StreamController<Uint8List> _healthEventPushes =
      StreamController<Uint8List>.broadcast();

  /// Health alert `0D` messages from the connected strap.
  Stream<Uint8List> get healthEventPushes => _healthEventPushes.stream;

  BandSessionSnapshot get _state => snapshot.value;
  set _state(BandSessionSnapshot next) => snapshot.value = next;

  /// The phone's Bluetooth state, without a permission check. Setup reads the
  /// radio before the Nearby permission is asked for.
  Future<BandRadioState> bluetoothState() => _radio.adapterState();

  /// Bluetooth turning on ([BandRadioState.ready]) or off.
  Stream<BandRadioState> get bluetoothChanges => _radio.changes;

  /// Asks the phone to turn Bluetooth on; the change arrives on
  /// [bluetoothChanges].
  Future<void> turnBluetoothOn() => _radio.turnOn();

  /// Advertisements the phone reports while setup runs a discovery window.
  Stream<List<BandScanHit>> get scanResults => _scanner.results;

  /// Runs one discovery window; completes when it ends.
  Future<void> startScan({required Duration window}) {
    _scans++;
    unawaited(_disarmStrapWait());
    return _scanner.start(window: window).whenComplete(() {
      _scans--;
      _resumeStrapWait();
    });
  }

  Future<void> stopScan() => _scanner.stop();

  /// Saves the strap picked in setup and drops any link to the old one.
  Future<void> pairWith(String mac, {String? name}) async {
    await _auth.markSetupPending();
    await _auth.saveMac(mac);
    if (name != null && name.trim().isNotEmpty) await _auth.saveName(name);
    await pairingChanged();
  }

  /// Saves a validated auth key and drops any link made with the old one.
  Future<void> saveAuthKey(String key) async {
    await _auth.save(key);
    await pairingChanged();
  }

  /// Removes the strap's address, name and key from this phone and drops the
  /// link. Health data saved on the phone stays.
  Future<void> forget() async {
    await disconnect();
    await _auth.forget();
    await pairingChanged();
  }

  Future<String?> savedStrapMac() => _auth.readMac();

  Future<String?> savedStrapName() => _auth.readName();

  /// The last battery the strap reported, or null before the first sync.
  Future<int?> savedBattery() => _auth.readBattery();

  @override
  void onClose() {
    unawaited(_alarmsChanged.close());
    unawaited(_healthEventPushes.close());
    _finishStrapWait(back: false);
    _invalidate();
    _releaseOpWaiters();
    unawaited(_session.disconnect());
    super.onClose();
  }

  /// Waits while [op] holds the link, so a sync can follow a short strap
  /// health settings read instead of failing "Strap busy". Returns at once
  /// when [op] does not hold it. Never throws: after [timeout] the caller
  /// tries as usual.
  Future<void> waitWhileHeldBy(
    BandSessionOp op, {
    Duration timeout = const Duration(seconds: 30),
  }) {
    if (_state.activeOp != op) return Future<void>.value();
    final waiter = Completer<void>();
    _opWaiters.add(waiter);
    final timer = Timer(timeout, () {
      if (waiter.isCompleted) return;
      _opWaiters.remove(waiter);
      waiter.complete();
    });
    return waiter.future.whenComplete(timer.cancel);
  }

  /// Completes every waiter once the link is free again.
  void _releaseOpWaiters() {
    if (_opWaiters.isEmpty) return;
    final waiting = List<Completer<void>>.of(_opWaiters);
    _opWaiters.clear();
    for (final waiter in waiting) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }

  /// Runs [body] as the one operation talking to the strap, after those that
  /// asked before it. For the holder of the band alerts lease, which keeps the
  /// link without a turn of its own and takes one only to set the strap up.
  Future<T> inTurn<T>(Future<T> Function() body) async {
    final release = await _takeTurn();
    try {
      return await body();
    } finally {
      release();
    }
  }

  /// Queues for the strap; the result gives the turn back.
  Future<void Function()> _takeTurn() async {
    final before = _turn;
    final done = Completer<void>();
    _turn = done.future;
    if (before != null) await before;
    return () {
      done.complete();
      if (identical(_turn, done.future)) _turn = null;
    };
  }

  Future<BandUnavailable?>? _userConnect;

  /// Connects to the paired strap for a Scan or Connect control; the link
  /// stays up. Null once connected, else why not: [BandUnavailable.failure] is
  /// null when another operation holds the strap. A call while one runs
  /// returns that one.
  Future<BandUnavailable?> connectStrap() => _userConnect ??= () async {
    endOwnerHold();
    try {
      (await open(BandSessionOp.strapConfig)).release();
      return null;
    } on BandUnavailable catch (error) {
      return error;
    } finally {
      _userConnect = null;
    }
  }();

  /// Takes the operation lock for [op], connects, and returns the lease.
  ///
  /// Throws [BandUnavailable] when another operation holds the link or the
  /// strap cannot be reached.
  Future<BandLease> open(BandSessionOp op) async {
    final holder = _state.activeOp;
    final live = op == BandSessionOp.liveHr;
    final shared = op.canShareLinkHeldBy(holder);
    void releaseLock() {
      if (shared || isClosed) return;
      if (live) {
        _state = _state.copyWith(liveHr: false);
        return;
      }
      if (_state.activeOp != op) return;
      try {
        _state = _state.copyWith(activeOp: BandSessionOp.none);
      } finally {
        _releaseOpWaiters();
        _resumeStrapWait();
      }
    }

    // A sync or a raw dump reads the strap for minutes over the channels live
    // HR streams on, so neither runs beside it.
    if (_state.liveHr &&
        (live || op == BandSessionOp.sync || op == BandSessionOp.dump)) {
      throw BandUnavailable(
        blockedReason(op, BandSessionOp.liveHr)!,
        heldBy: BandSessionOp.liveHr,
      );
    }
    if (!shared) {
      // Live HR runs beside every operation but these.
      final blocked =
          !live ||
              holder == BandSessionOp.sync ||
              holder == BandSessionOp.dump ||
              holder == BandSessionOp.restart
          ? blockedReason(op, holder)
          : null;
      if (blocked != null) throw BandUnavailable(blocked, heldBy: holder);
      try {
        _state = live
            ? _state.copyWith(liveHr: true)
            : _state.copyWith(activeOp: op);
      } catch (_) {
        // A throwing snapshot observer must not leave the lock held by a
        // lease nobody owns. The value is stored before observers run.
        try {
          releaseLock();
        } catch (_) {}
        rethrow;
      }
    }

    // The band alerts and live HR leases last for hours and take a turn only
    // for their own writes; a restart ends the sync it interrupts. None of
    // them waits for a turn here.
    final turn = op == BandSessionOp.bandAlerts ||
            live ||
            (shared && holder == BandSessionOp.sync)
        ? null
        : await _takeTurn();
    void release() {
      turn?.call();
      releaseLock();
    }

    try {
      return BandLease._(op, await _ensureConnected(), release);
    } catch (_) {
      release();
      rethrow;
    }
  }

  /// Runs [body] with the link leased for [op], releasing it afterwards.
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    final lease = await open(op);
    try {
      return await body(lease.link);
    } finally {
      lease.release();
    }
  }

  Future<BandLink> _ensureConnected() {
    final existing = _connecting;
    if (existing != null) return existing;
    if (disconnectedByOwner) {
      return Future<BandLink>.error(
        const BandUnavailable(
          strapDisconnectedMessage,
          failure: BandFailure.interrupted,
        ),
      );
    }
    unawaited(_auth.saveKeyRejected(false));
    // A strap wait that has reached the strap is in its handshake; dropping
    // that link to open another one only loses it.
    final reached = _state.isConnecting ? _strapWait?.attempt : null;
    if (reached == null) unawaited(_disarmStrapWait());
    final attempt = reached == null ? ++_generation : _generation;
    late final Future<BandLink> connecting;
    final started = reached == null
        ? _connect(attempt)
        : reached.future.then((_) {
            if (attempt != _generation) _interrupted();
            return _connect(attempt);
          });
    connecting = started.whenComplete(() {
      if (!identical(_connecting, connecting)) return;
      _connecting = null;
      _resumeStrapWait();
    });
    return _connecting = connecting;
  }

  /// Cancels the current attempt; the caller must also disconnect the
  /// transport, which cancels its own attempt.
  int _invalidate() {
    _connecting = null;
    connectPhase.value = null;
    _cancelBluetoothOnWait();
    return ++_generation;
  }

  Never _interrupted() => throw BandUnavailable(
    bandFailureMessage(BandFailure.interrupted),
    failure: BandFailure.interrupted,
  );

  /// Stored MAC and key are read per attempt, so a re-paired strap is used.
  Future<BandLink> _connect(int attempt) async {
    final mac = await _auth.readMac();
    final key = await _auth.readBytes();
    if (attempt != _generation) _interrupted();
    if (mac == null || mac.isEmpty || key == null) {
      _fail(BandFailure.notPaired, attempt);
    }
    if (!_macPattern.hasMatch(mac)) _fail(BandFailure.invalidAddress, attempt);

    final BandLink link;
    final binding = _binding;
    if (_session.isReady &&
        binding != null &&
        identical(_session.link, binding.link) &&
        binding.mac == mac &&
        listEquals(binding.key, key)) {
      link = binding.link;
    } else {
      final radio = await _radio.check();
      if (attempt != _generation) _interrupted();
      switch (radio) {
        case BandRadioState.off:
          _fail(BandFailure.bluetoothOff, attempt);
        case BandRadioState.permissionMissing:
          _fail(BandFailure.permissionMissing, attempt);
        case BandRadioState.ready:
      }
      _state = _state.copyWith(
        linkState: BandLinkState.connecting,
        clearError: true,
      );
      final result = await _session.connect(mac: mac, authKey: key);
      if (attempt != _generation) _interrupted();
      connectPhase.value = null;
      switch (result) {
        case BandConnected(link: final connected):
          link = connected;
        case BandConnectFailed(:final failure, :final strapInRange):
          _setupFailedInRange = strapInRange;
          _fail(failure, attempt);
      }
      _bind(link, mac, key);
      await _saveBattery(link);
    }
    _keyRejected = false;
    _setupFailedInRange = false;
    _state = _state.copyWith(
      linkState: BandLinkState.connected,
      clearError: true,
    );
    await _enableLiveActivityIfForeground(link);
    return link;
  }

  void _bind(BandLink link, String mac, Uint8List key) {
    _attachLinkCallbacks(link);
    _binding = (link: link, mac: mac, key: key);
    unawaited(link.lost.then((_) => _onLinkLost(link)));
  }

  void _attachLinkCallbacks(BandLink link) {
    link.onBatteryUpdate = _onBatteryUpdate;
    link.onLiveActivityUpdate = _onLiveActivityUpdate;
    link.onAlarmsChanged = () {
      if (!_alarmsChanged.isClosed) _alarmsChanged.add(null);
    };
    link.onSettingsPush = _settingsPushes.add;
    link.onHealthEvent = _healthEventPushes.add;
    final status = link.batteryStatus;
    if (status != null) batteryStatus.value = status;
    final activity = link.liveActivity;
    if (activity != null) liveActivity.value = activity;
  }

  void _onBatteryUpdate(StrapBatteryStatus status) {
    batteryStatus.value = status;
    unawaited(_saveBatteryLevel(status.level));
  }

  void _onLiveActivityUpdate(StrapLiveActivity activity) {
    liveActivity.value = activity;
  }

  Future<void> _enableLiveActivityIfForeground(BandLink link) async {
    if (!_foreground ||
        !link.hasModuleChannel ||
        identical(_liveActivityNotifyingLink, link)) {
      return;
    }
    _liveActivityNotifyingLink = link;
    await link.setLiveActivityNotifications(true);
    if (!_foreground && identical(_liveActivityNotifyingLink, link)) {
      _liveActivityNotifyingLink = null;
      await link.setLiveActivityNotifications(false);
    }
  }

  /// Stores the level read during the connect, so a strap that never synced
  /// still shows its battery. The level is optional; a storage failure must
  /// not fail the connect.
  Future<void> _saveBattery(BandLink link) =>
      _saveBatteryLevel(link.batteryPercent);

  Future<void> _saveBatteryLevel(int? level) async {
    if (level == null) return;
    try {
      await _auth.saveBattery(level);
    } catch (_) {}
  }

  Never _fail(BandFailure failure, int attempt) {
    if (attempt == _generation) {
      if (failure == BandFailure.bluetoothOff && _foreground) {
        _armBluetoothOnWait();
      }
      _publishFailure(failure);
    }
    throw BandUnavailable(bandFailureMessage(failure), failure: failure);
  }

  void _publishFailure(BandFailure failure) {
    final rejected = failure == BandFailure.keyRejected;
    if (rejected) {
      _keyRejected = true;
      unawaited(_auth.saveKeyRejected(true));
    }
    _state = _state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: bandFailureMessage(failure),
      failure: failure,
    );
    if (rejected) _finishStrapWait(back: false);
  }

  /// Whether [waitForStrap] may wait: a strap is paired and reachable by this
  /// app, its key was not rejected and the owner did not disconnect it.
  /// True while the strap is connected or an attempt for it is on, the
  /// low-power one included.
  bool get isReachingStrap =>
      _connecting != null ||
      _session.isReady ||
      (_strapWait?.armed ?? false);

  bool get canWaitForStrap =>
      !isClosed &&
      !_keyRejected &&
      !disconnectedByOwner &&
      switch (_state.failure) {
        BandFailure.notPaired ||
        BandFailure.invalidAddress ||
        BandFailure.permissionMissing => false,
        _ => true,
      };

  /// Waits, with no time limit, until the strap is connected and free, then
  /// completes with true. While nothing else uses the strap, the phone looks
  /// for it in its low-power mode; any other operation takes the strap at once
  /// and the wait goes on after it. App pause does not end the wait.
  ///
  /// Completes with false when waiting has no purpose any more: see
  /// [canWaitForStrap] and [stopWaitingForStrap]. One wait exists at a time.
  Future<bool> waitForStrap(void Function(String) log) {
    final running = _strapWait;
    if (running != null) return running.done.future;
    if (!canWaitForStrap) return Future<bool>.value(false);
    final wait = _strapWait = _StrapWait(log);
    log('strap wait started');
    wait.radio = _radio.changes.listen((state) => _onWaitRadio(wait, state));
    _resumeStrapWait();
    return wait.done.future;
  }

  /// Ends [waitForStrap] and its low-power connect.
  Future<void> stopWaitingForStrap() {
    final dropped = _disarmStrapWait();
    _finishStrapWait(back: _session.isReady);
    return dropped;
  }

  void _onWaitRadio(_StrapWait wait, BandRadioState state) {
    if (!identical(_strapWait, wait)) return;
    if (state != BandRadioState.ready) {
      wait.radioOff = true;
      _setupFailedInRange = false;
      unawaited(_disarmStrapWait());
    } else if (wait.radioOff) {
      wait.radioOff = false;
      _resumeStrapWait();
    }
  }

  /// Moves the wait on when the strap is free: completes it on a ready link,
  /// else arms one low-power connect. Every event that can free the strap or
  /// change the answer calls this; no timer does.
  void _resumeStrapWait() {
    final wait = _strapWait;
    if (wait == null || wait.armed) return;
    if (_connecting != null || _state.activeOp != BandSessionOp.none) return;
    if (_session.isReady) {
      _finishStrapWait(back: true);
    } else if (!wait.radioOff && !_setupFailedInRange && _scans == 0) {
      unawaited(_armStrapWait(wait));
    }
  }

  Future<void> _armStrapWait(_StrapWait wait) async {
    wait.armed = true;
    wait.attempt = Completer<void>();
    final attempt = ++_generation;
    try {
      final mac = await _auth.readMac();
      final key = await _auth.readBytes();
      if (attempt != _generation) return;
      if (mac == null || !_macPattern.hasMatch(mac) || key == null) {
        _finishStrapWait(back: false);
        return;
      }
      final radio = await _radio.check();
      if (attempt != _generation) return;
      switch (radio) {
        case BandRadioState.off:
          wait
            ..armed = false
            ..radioOff = true;
          return;
        case BandRadioState.permissionMissing:
          _publishFailure(BandFailure.permissionMissing);
          _finishStrapWait(back: false);
          return;
        case BandRadioState.ready:
      }
      wait.log('strap wait: low-power connect on');
      final result = await _session.connectWhenInRange(
        mac: mac,
        authKey: key,
        onReturned: () {
          wait.log('strap returned after ${wait.seconds} s');
          _state = _state.copyWith(
            linkState: BandLinkState.connecting,
            clearError: true,
          );
        },
        onTryFailed: (failed) => _onWaitTryFailed(wait, failed),
      );
      if (attempt != _generation) return;
      wait.armed = false;
      // Those who joined go on once the result below is applied.
      wait.endAttempt();
      switch (result) {
        case BandConnected(:final link):
          wait.log('strap handshake ok');
          connectPhase.value = null;
          _bind(link, mac, key);
          unawaited(_saveBattery(link));
          await _connectUnasked();
        case BandConnectFailed():
          _setupFailedInRange = true;
          _onWaitTryFailed(wait, result);
      }
    } catch (error) {
      wait.log('strap wait failed: $error');
      if (attempt == _generation && identical(_strapWait, wait)) {
        wait.endAttempt();
        _finishStrapWait(back: false);
      }
    }
  }

  void _onWaitTryFailed(_StrapWait wait, BandConnectFailed failed) {
    wait.log(
      'strap handshake failed: ${failed.failure.name}'
      '${failed.strapInRange ? ', strap in range' : ', strap not in range'}',
    );
    connectPhase.value = null;
    _publishFailure(failed.failure);
  }

  /// Cancels the wait's low-power connect, if one is on. The wait itself
  /// stays until [_finishStrapWait].
  Future<void> _disarmStrapWait() {
    final wait = _strapWait;
    if (wait == null || !wait.armed) return Future<void>.value();
    wait.armed = false;
    _generation++;
    wait.endAttempt();
    connectPhase.value = null;
    if (_state.isConnecting) {
      _state = _state.copyWith(
        linkState: BandLinkState.disconnected,
        clearError: true,
      );
    }
    return _session.disconnect();
  }

  void _finishStrapWait({required bool back}) {
    final wait = _strapWait;
    if (wait == null) return;
    _strapWait = null;
    wait.endAttempt();
    unawaited(wait.radio.cancel());
    wait.log(
      'strap wait ended: ${back ? 'strap ready' : 'stopped'}, '
      'waited ${wait.seconds} s in total',
    );
    wait.done.complete(back);
  }

  /// Waits for Bluetooth to come back on, then makes one attempt.
  void _armBluetoothOnWait() {
    if (_bluetoothOnWait != null) return;
    _bluetoothOnWait = _radio.changes.listen((state) {
      if (state != BandRadioState.ready) return;
      _cancelBluetoothOnWait();
      if (_keyRejected) return;
      unawaited(_connectUnasked());
    });
  }

  void _cancelBluetoothOnWait() {
    final wait = _bluetoothOnWait;
    _bluetoothOnWait = null;
    unawaited(wait?.cancel());
  }

  Future<void> _connectUnasked() async {
    try {
      await _ensureConnected();
    } on BandUnavailable {
      // The snapshot carries the reason; the wait has no caller to tell.
    }
  }

  /// Disconnects the strap for the owner; ends [waitForStrap] too.
  Future<void> disconnect() {
    unawaited(_auth.saveConnectHold(true));
    _setupFailedInRange = false;
    _finishStrapWait(back: false);
    return _disconnectLink();
  }

  Future<void> _disconnectLink() async {
    final mine = _invalidate();
    _liveActivityNotifyingLink = null;
    await _session.disconnect();
    // A newer attempt owns the state once it has started.
    if (mine != _generation) return;
    _state = _state.copyWith(
      linkState: BandLinkState.disconnected,
      clearError: true,
    );
  }

  /// Called after the saved strap or auth key changed.
  Future<void> pairingChanged() async {
    _keyRejected = false;
    unawaited(_auth.saveKeyRejected(false));
    // Held while the old link drops, so nothing waits on it.
    await disconnect();
    // A new pairing is the owner asking for that strap.
    endOwnerHold();
  }

  /// A link replaced or disconnected by the session is not "lost".
  void _onLinkLost(BandLink link) {
    if (!identical(_session.link, link)) return;
    _liveActivityNotifyingLink = null;
    _state = _state.copyWith(
      linkState: BandLinkState.error,
      errorMessage: bandFailureMessage(BandFailure.linkLost),
      failure: BandFailure.linkLost,
    );
    if (keepLinkedInBackground && !_foreground) {
      unawaited(waitForStrap(_log));
    }
  }

  Future<void> onAppResumed() async {
    _foreground = true;
    if (_keyRejected || disconnectedByOwner) return;
    try {
      final link = await _ensureConnected();
      await _enableLiveActivityIfForeground(link);
    } on BandUnavailable {
      // The snapshot already carries the reason; resume has no caller to tell.
    }
  }

  Future<void> onAppPaused() async {
    _foreground = false;
    _cancelBluetoothOnWait();
    final link = _session.link;
    if (_session.isReady && link != null && link.hasModuleChannel) {
      _liveActivityNotifyingLink = null;
      await link.setLiveActivityNotifications(false);
    }
    if (_state.activeOp != BandSessionOp.none || _state.liveHr) return;
    // Band alerts still want the strap, so keep what is looking for it.
    if (_strapWait != null) return;
    if (keepLinkedInBackground && canWaitForStrap) {
      unawaited(waitForStrap(_log));
      return;
    }
    await _disconnectLink();
  }
}
