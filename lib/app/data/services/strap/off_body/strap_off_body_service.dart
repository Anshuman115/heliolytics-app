import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/data/models/wear_observation.dart';
import 'package:heliolytics/app/data/services/notifications/off_body_notifier.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/off_body/settings_read.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_transition_log.dart';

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
/// Wear comes from settings group `00` key `0x10`, queried at connect and on
/// each [fetch] and updated by `04` pushes. It is unknown when absent or
/// while the link is down. The phone note is its own preference, posted once
/// while the strap reports off body. Every change goes to [WearTransitionLog].
class StrapOffBodyService extends GetxService {
  StrapOffBodyService({
    required BandSessionService band,
    required SettingsStore store,
    required WearTransitionLog transitions,
    required OffBodyNotifier notifier,
    DateTime Function()? now,
    void Function(String)? log,
    this.timeout = const Duration(seconds: 4),
  }) : _band = band,
       _store = store,
       _transitions = transitions,
       _notifier = notifier,
       _now = now ?? DateTime.now,
       _log = log ?? _defaultLog,
       _phoneNote = store.getBool(phoneNoteKey) ?? true {
    _connected = band.snapshot.value.isConnected;
    _subs.add(band.snapshot.listen(_onSnapshot));
    _subs.add(band.settingsPushes.listen(_onPush));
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
  final List<StreamSubscription<Object?>> _subs = [];

  late final Future<void> _startup;
  late bool _connected;
  bool _phoneNote;
  bool? _strapSwitch;
  DateTime? _lastWornAt;
  bool _noteShown = false;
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

  /// Forget: removes one strap's stored wear changes.
  Future<void> forgetStrap(String mac) => _transitions.clear(mac);

  Future<void> _readAll(BandLink link) async {
    final wearRead = await _query(link, wearGroup, wearKey);
    _applyWear(wearRead?.bools[wearKey]);
    final switchRead = await _query(link, generalGroup, wearSwitchKey);
    _strapSwitch = switchRead?.bools[wearSwitchKey];
  }

  /// One query; a reply for another group does not complete it.
  Future<SettingsRead?> _query(BandLink link, int group, int key) async {
    final payload = settingsQuery(group, key);
    for (var i = 0; i < 3; i++) {
      final reply = await _exchange(link, payload);
      if (reply == null || reply.isEmpty) return null;
      final read = parseSettingsRead(reply);
      if (read == null || read.group == group) return read;
    }
    return null;
  }

  Future<Uint8List?> _exchange(BandLink link, List<int> payload) async {
    final waiter = link.awaitEndpointPayload(
      strapHealthConfigEndpoint,
      timeout: timeout,
    );
    _log('→ settings ${_hex(payload)}');
    await link.sendEndpointPayload(
      strapHealthConfigEndpoint,
      payload,
      encrypt: true,
    );
    final reply = await waiter;
    _log('← settings ${reply == null ? 'timeout' : _hex(reply)}');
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

  void _applyWear(bool? worn) {
    final at = _now();
    wear.value = WearObservation(worn: worn, at: at);
    if (worn == true) _lastWornAt = at;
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
      _log('link lost; wear unknown');
      _applyWear(null);
      _publish();
    }
    if (!was && _connected) _queryWhenFree = true;
    if (_queryWhenFree && _connected && next.activeOp == BandSessionOp.none) {
      _queryWhenFree = false;
      scheduleMicrotask(() => unawaited(fetch()));
    }
  }

  /// Posts the phone note once while off body with reminders on; clears it
  /// otherwise.
  void _syncNote() {
    final want = wear.value.worn == false && _phoneNote;
    if (want == _noteShown) return;
    _noteShown = want;
    _log(want ? 'off-body note posted' : 'off-body note cleared');
    unawaited(want ? _notifier.show() : _notifier.cancel());
  }

  /// Startup: a note left by a dead process is stale, and a state that was
  /// known when it died becomes unknown.
  Future<void> _clearStale() async {
    await _notifier.cancel();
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
