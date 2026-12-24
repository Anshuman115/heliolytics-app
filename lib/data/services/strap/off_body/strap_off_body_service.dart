import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/data/models/wear_observation.dart';
import 'package:heliolytics/data/services/notifications/off_body_notifier.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/off_body/settings_read.dart';
import 'package:heliolytics/data/services/strap/wear/wear_transition_log.dart';

/// The strap does not report the wear-alert switch (General key `0x2C`), so
/// nothing was written.
class StrapSwitchUnsupported implements Exception {
  const StrapSwitchUnsupported();

  @override
  String toString() => 'The strap does not report this switch.';
}

/// The strap's wear status, the strap's wear-alert switch and the phone's
/// off-body reminder (Reference §7.2).
///
/// Wear comes from settings group `00` key `0x10`, queried at connect, on
/// each [fetch], every [pollEvery] while the link is up and idle (the Helio
/// Strap does not push wear changes), and updated by `04` pushes when a
/// strap sends them. It is unknown when absent or while the link is down.
/// The phone note is its own preference, raised while the strap reports off
/// body and cleared once it is worn or charging; a lost link leaves it as it
/// is. Every change goes to [WearTransitionLog].
class StrapOffBodyService extends GetxService {
  StrapOffBodyService({
    required BandSessionService band,
    required SettingsStore store,
    required WearTransitionLog transitions,
    required OffBodyNotifier notifier,
    DateTime Function()? now,
    void Function(String)? log,
    this.timeout = const Duration(seconds: 4),
    this.pollEvery = const Duration(minutes: 1),
  }) : _band = band,
       _store = store,
       _transitions = transitions,
       _notifier = notifier,
       _now = now ?? DateTime.now,
       _log = log ?? _defaultLog,
       _phoneNote = store.getBool(phoneNoteKey) ?? true {
    _connected = band.snapshot.value.isConnected;
    if (_connected) _startPolling();
    _subs.add(band.snapshot.listen(_onSnapshot));
    _subs.add(band.settingsPushes.listen(_onPush));
    _subs.add(band.batteryStatus.listen((_) => _syncNote()));
    _startup = _clearStale();
  }

  /// The phone reminder preference; defaults on.
  static const String phoneNoteKey = 'wear_reminder';

  final BandSessionService _band;
  final SettingsStore _store;
  final WearTransitionLog _transitions;
  final OffBodyNotifier _notifier;
  final DateTime Function() _now;
  final void Function(String) _log;
  final Duration timeout;

  /// How often wear is asked again while the link is up.
  final Duration pollEvery;
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _poll;
  int _pollMisses = 0;

  late final Future<void> _startup;
  late bool _connected;
  bool _phoneNote;
  bool? _strapSwitch;
  DateTime? _lastWornAt;
  bool? _noteWanted;
  bool _queryWhenFree = false;
  Future<void> _writes = Future<void>.value();

  /// The strap's wear status with its observation time.
  final Rx<WearObservation> wear = Rx(const WearObservation());

  /// The last value read or written; null before the first read.
  final Rxn<StrapOffBodyReminder> reminder = Rxn<StrapOffBodyReminder>();

  /// Queries wear and the strap switch when the strap is reachable, and
  /// returns what is known. A strap that cannot be reached leaves wear
  /// unknown and the switch as last read; it never throws.
  Future<StrapOffBodyReminder> fetch() async {
    await _startup;
    try {
      await _band.withLink<void>(BandSessionOp.strapConfig, _readAll);
    } on BandUnavailable catch (e) {
      _log('wear query skipped: ${e.message}');
      if (e.failure == null) _queryWhenFree = true;
    } catch (error) {
      _log('wear query failed: $error');
      _applyWear(null);
    }
    return _publish();
  }

  /// Turns the strap's wear-alert switch on or off: write, then read back.
  /// Throws [StrapSwitchUnsupported], without any write, when the strap does
  /// not report the key.
  Future<StrapOffBodyReminder> setBuzz(bool enabled) => _serial(() async {
    _band.endOwnerHold();
    await _band.withLink<void>(BandSessionOp.strapConfig, (link) async {
      final read = await _query(link, generalGroup, wearSwitchKey);
      final current = read?.bools[wearSwitchKey];
      if (read == null || current == null) {
        _strapSwitch = null;
        _log('wear switch key 0x2c not reported; no write');
        _publish();
        throw const StrapSwitchUnsupported();
      }
      _strapSwitch = current;
      if (current != enabled) {
        final ack = await _exchange(
          link,
          settingsBoolWrite(generalGroup, read.version, wearSwitchKey, enabled),
        );
        if (ack == null || ack.isEmpty || ack[0] != 0x06) {
          throw StateError('wear switch write was not accepted');
        }
        final back = await _query(link, generalGroup, wearSwitchKey);
        _strapSwitch = back?.bools[wearSwitchKey];
        _log('wear switch read back: $_strapSwitch');
        if (_strapSwitch != enabled) {
          _publish();
          throw StateError('wear switch read-back differs');
        }
      }
    });
    return _publish();
  });

  /// Turns the phone reminder on or off. The strap switch is not touched.
  Future<StrapOffBodyReminder> setPhoneNote(bool enabled) async {
    await _store.set(phoneNoteKey, enabled);
    _phoneNote = enabled;
    _syncNote();
    return _publish();
  }

  /// Forget: removes one strap's stored wear changes and its note.
  Future<void> forgetStrap(String mac) async {
    _noteWanted = null;
    await _notifier.cancel();
    await _transitions.clear(mac);
  }

  Future<void> _readAll(BandLink link) async {
    final wearRead = await _query(link, wearGroup, wearKey);
    _applyWear(wearRead?.bools[wearKey]);
    final switchRead = await _query(link, generalGroup, wearSwitchKey);
    _strapSwitch = switchRead?.bools[wearSwitchKey];
  }

  /// Polls stop after this many misses in a row until the next connect.
  static const int pollMissLimit = 3;

  void _startPolling() {
    _poll?.cancel();
    _pollMisses = 0;
    _poll = Timer.periodic(pollEvery, (_) => unawaited(_pollWear()));
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  /// Asks wear once while the reminder is on and the link is idle; only a
  /// changed answer is applied, and a missed answer leaves the last known
  /// state (Reference off-body-reminder §4.3).
  Future<void> _pollWear() async {
    final holder = _band.snapshot.value.activeOp;
    if (!_phoneNote ||
        !_connected ||
        (holder != BandSessionOp.none &&
            !BandSessionOp.wearCheck.canShareLinkHeldBy(holder))) {
      return;
    }
    // Under band alerts the query shares their link; otherwise it is a short
    // settings read, which a starting sync waits out.
    final op = holder == BandSessionOp.none
        ? BandSessionOp.strapConfig
        : BandSessionOp.wearCheck;
    bool? worn;
    try {
      await _band.withLink<void>(op, (link) async {
        final read = await _query(link, wearGroup, wearKey, quiet: true);
        worn = read?.bools[wearKey];
      });
    } on BandUnavailable {
      return; // Busy, not a miss.
    } catch (error) {
      _log('wear poll failed: $error');
    }
    if (worn == null) {
      if (++_pollMisses >= pollMissLimit) {
        _log('wear poll stopped after $_pollMisses misses until reconnect');
        _stopPolling();
      }
      return;
    }
    _pollMisses = 0;
    if (worn != wear.value.worn) _applyWear(worn);
  }

  /// One query; a reply for another group does not complete it.
  Future<SettingsRead?> _query(
    BandLink link,
    int group,
    int key, {
    bool quiet = false,
  }) async {
    final payload = settingsQuery(group, key);
    for (var i = 0; i < 3; i++) {
      final reply = await _exchange(link, payload, quiet: quiet);
      if (reply == null || reply.isEmpty) return null;
      final read = parseSettingsRead(reply);
      if (read == null || read.group == group) return read;
    }
    return null;
  }

  /// A [quiet] exchange (the minute poll) logs only a missed answer.
  Future<Uint8List?> _exchange(
    BandLink link,
    List<int> payload, {
    bool quiet = false,
  }) async {
    final waiter = link.awaitEndpointPayload(
      strapHealthConfigEndpoint,
      timeout: timeout,
    );
    if (!quiet) _log('→ settings ${_hex(payload)}');
    await link.sendEndpointPayload(
      strapHealthConfigEndpoint,
      payload,
      encrypt: true,
    );
    final reply = await waiter;
    if (!quiet || reply == null) {
      _log('← settings ${reply == null ? 'timeout' : _hex(reply)}');
    }
    return reply;
  }

  void _onPush(Uint8List payload) {
    final read = parseSettingsRead(payload);
    if (read == null) return;
    _log('← settings push ${_hex(payload)}');
    if (read.group == wearGroup && read.bools.containsKey(wearKey)) {
      _applyWear(read.bools[wearKey]);
    } else if (read.group == generalGroup &&
        read.bools.containsKey(wearSwitchKey)) {
      _strapSwitch = read.bools[wearSwitchKey];
    } else {
      return;
    }
    _publish();
  }

  /// Takes a fresh observation. A repeat only refreshes its time: it is not
  /// a transition, so nothing is stored or logged (Reference §7.1).
  void _applyWear(bool? worn) {
    final at = _now();
    final changed = worn != wear.value.worn;
    wear.value = WearObservation(worn: worn, at: at);
    if (worn == true) _lastWornAt = at;
    if (!changed) return;
    _log('wear ${worn == null ? 'unknown' : (worn ? 'worn' : 'off body')}');
    unawaited(_record(at, worn));
    _syncNote();
  }

  Future<void> _record(DateTime at, bool? worn) async {
    try {
      final mac = await _band.savedStrapMac() ?? 'strap';
      await _transitions.record(mac, at, worn);
    } catch (error) {
      _log('wear transition not stored: $error');
    }
  }

  void _onSnapshot(BandSessionSnapshot next) {
    final was = _connected;
    _connected = next.isConnected;
    if (was && !_connected) {
      _stopPolling();
      _log('link lost; wear unknown');
      _applyWear(null);
      _publish();
    }
    if (!was && _connected) {
      _queryWhenFree = true;
      _startPolling();
    }
    final holder = next.activeOp;
    if (_queryWhenFree &&
        _connected &&
        (holder == BandSessionOp.none ||
            BandSessionOp.strapConfig.canShareLinkHeldBy(holder))) {
      _queryWhenFree = false;
      scheduleMicrotask(() => unawaited(fetch()));
    }
  }

  /// Raises the phone note while off body with reminders on and clears it once
  /// worn, charging or switched off. An unknown wear state changes nothing.
  void _syncNote() {
    final worn = wear.value.worn;
    final charging = _band.batteryStatus.value?.isCharging ?? false;
    final want = _phoneNote && !charging && worn == false;
    if (!want && _phoneNote && !charging && worn == null) return;
    if (want == _noteWanted) return;
    _noteWanted = want;
    _log(want ? 'off-body note raised' : 'off-body note cleared');
    unawaited(want ? _notifier.show() : _notifier.cancel());
  }

  /// Startup: a state that was known when the last process died becomes
  /// unknown. A note it left stays until wear is read again.
  Future<void> _clearStale() async {
    if (!_phoneNote) await _notifier.cancel();
    try {
      final mac = await _band.savedStrapMac() ?? 'strap';
      await _transitions.recover(mac, _now());
    } catch (error) {
      _log('wear recovery failed: $error');
    }
  }

  StrapOffBodyReminder _publish() {
    final value = StrapOffBodyReminder(
      buzz: _strapSwitch,
      phoneNote: _phoneNote,
      onWristAt: _lastWornAt?.toUtc().toIso8601String(),
    );
    reminder.value = value;
    return value;
  }

  Future<T> _serial<T>(Future<T> Function() job) {
    final run = _writes.then((_) => job());
    _writes = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  @override
  void onClose() {
    _poll?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    super.onClose();
  }

  static String _hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

  static void _defaultLog(String message) =>
      AppLogger.instance.log(message, tag: 'off-body');
}
