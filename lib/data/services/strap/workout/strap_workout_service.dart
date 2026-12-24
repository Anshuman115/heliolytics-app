import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_link_when_free.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_exchange.dart';
import 'package:heliolytics/data/services/strap/workout/strap_workout_plan.dart';
import 'package:heliolytics/data/services/strap/workout/strap_workout_protocol.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

/// Makes the strap record the workout the phone records, so the strap keeps
/// its own copy.
///
/// The phone never waits for it. What the strap should be doing is stored; a
/// strap that is away or busy is brought up to date when it is free again. A
/// workout this app did not start is never touched.
class StrapWorkoutService extends GetxService {
  StrapWorkoutService({
    required BandSessionService band,
    required SettingsStore store,
    required Rx<WorkoutRecording?> recording,
    DateTime Function()? now,
  }) : _band = band,
       _store = store,
       _recording = recording,
       _now = now ?? DateTime.now {
    _plans = _read();
    _worker = ever(recording, _onRecording);
    _connected = band.snapshot.value.isConnected;
    _link = band.snapshot.listen(_onLink);
    if (_connected) unawaited(_settle());
  }

  static const String storageKey = 'strap_workouts';

  /// A strap reached later than this after the start leaves the workout to the
  /// phone.
  static const Duration startWindow = Duration(minutes: 2);

  static const Duration retryAfter = Duration(seconds: 30);

  final BandSessionService _band;
  final SettingsStore _store;
  final Rx<WorkoutRecording?> _recording;
  final DateTime Function() _now;
  final Lock _lock = Lock();
  late final List<StrapWorkoutPlan> _plans;
  late final Worker _worker;
  late final StreamSubscription<BandSessionSnapshot> _link;
  late bool _connected;
  Timer? _retry;
  String? _seen;

  /// Ends every strap workout whose phone workout is gone. Call it once the
  /// phone has restored its own.
  void endOrphans() {
    final current = _recording.value?.clientId;
    var changed = false;
    for (final plan in _plans) {
      if (plan.ended || plan.clientId == current) continue;
      _end(plan);
      changed = true;
    }
    if (changed) _changed();
  }

  void _onLink(BandSessionSnapshot next) {
    final reconnected = next.isConnected && !_connected;
    _connected = next.isConnected;
    if (reconnected) unawaited(_settle());
  }

  void _onRecording(WorkoutRecording? value) {
    if (value == null) return endOrphans();
    final session = value.session;
    final plan = _plans.firstWhereOrNull((p) => p.clientId == value.clientId);
    if (plan == null) {
      _add(value);
    } else if (plan.wanted != session.state) {
      plan
        ..wanted = session.state
        ..activeSec = session.elapsedSec ?? plan.activeSec;
      _changed();
    }
  }

  void _add(WorkoutRecording value) {
    if (value.clientId == _seen) return;
    _seen = value.clientId;
    final session = value.session;
    final sport = sportById(session.sportId);
    final type = sport?.strapType;
    // Outdoor GPS sports stay on the phone: the strap waits for phone fixes.
    if (type == null || type > 0xff || sport!.gps && value.outdoor) return;
    if (session.state == WorkoutSessionState.finished) return;
    final plan = StrapWorkoutPlan(
      clientId: value.clientId,
      sport: type,
      startSec: session.startedAt.millisecondsSinceEpoch ~/ 1000,
      wanted: session.state,
      activeSec: session.elapsedSec ?? 0,
    );
    if (!_canStart(plan)) return;
    for (final older in _plans.where((p) => !p.ended)) {
      _end(older);
    }
    _plans.add(plan);
    _changed();
  }

  void _end(StrapWorkoutPlan plan) {
    if (plan.wanted == WorkoutSessionState.recording) {
      plan.activeSec = _now().millisecondsSinceEpoch ~/ 1000 - plan.startSec;
    }
    plan.wanted = WorkoutSessionState.finished;
  }

  bool _canStart(StrapWorkoutPlan plan) =>
      _now().millisecondsSinceEpoch ~/ 1000 - plan.startSec <=
      startWindow.inSeconds;

  void _changed() {
    _save();
    unawaited(_settle());
  }

  Future<void> _settle() => _lock.synchronized(() async {
    _retry?.cancel();
    _retry = null;
    while (!isClosed) {
      _plans.removeWhere((p) => !p.asked && (p.ended || !_canStart(p)));
      _save();
      final plan = _plans.firstWhereOrNull((p) => !p.settled);
      if (plan == null) return;
      final bool moved;
      try {
        moved = await _band.withLinkWhenFree<bool>(
          BandSessionOp.strapConfig,
          (link) => _bring(link, plan),
        );
      } on BandUnavailable catch (e) {
        _log('waiting for the strap: ${e.message}');
        // A strap that is away comes back through _onLink.
        return e.heldBy == null ? null : _retryLater();
      } catch (error) {
        _log('failed: $error');
        return _retryLater();
      }
      _save();
      if (!moved) return _retryLater();
    }
  });

  void _retryLater() => _retry = Timer(retryAfter, () => unawaited(_settle()));

  /// Takes [plan] one step further. False when the strap did not follow.
  Future<bool> _bring(BandLink link, StrapWorkoutPlan plan) async {
    final state = await _state(link);
    if (state == null) return false;
    if (!state.isActive) {
      if (plan.onStrap == null && !plan.ended && _canStart(plan)) {
        return _start(link, plan);
      }
      _log('the strap is not running it any more');
      return _drop(plan);
    }
    if (!plan.owns(startSec: state.startSec!, sport: state.sport!)) {
      _log('the strap runs another workout; left alone');
      return _drop(plan);
    }
    plan
      ..strapStartSec = state.startSec
      ..onStrap = state.paused
          ? WorkoutSessionState.paused
          : WorkoutSessionState.recording;
    return _follow(link, plan);
  }

  Future<bool> _start(BandLink link, StrapWorkoutPlan plan) async {
    final allowed = await _send(link, strapWorkoutRequest(plan.sport));
    if (allowed != true) {
      _log('start of sport ${plan.sport} refused; phone only');
      return _drop(plan);
    }
    // Stored first: a link lost after this write can leave it running.
    plan.asked = true;
    await _save();
    final started = await _send(link, strapWorkoutStarted(plan.startSec));
    if (started == null) return false;
    if (!started) {
      _log('start refused; phone only');
      return _drop(plan);
    }
    plan
      ..onStrap = WorkoutSessionState.recording
      ..strapStartSec = (await _state(link))?.startSec;
    _log('started, strap start ${plan.strapStartSec}');
    return true;
  }

  Future<bool> _follow(BandLink link, StrapWorkoutPlan plan) async {
    final wanted = plan.wanted;
    if (wanted == plan.onStrap) return true;
    if (wanted == WorkoutSessionState.recording) {
      if (!await _change(link, plan, StrapWorkoutAction.resume)) return false;
      plan.onStrap = wanted;
      return true;
    }
    if (plan.onStrap != WorkoutSessionState.paused) {
      if (!await _change(link, plan, StrapWorkoutAction.pause)) return false;
      plan.onStrap = WorkoutSessionState.paused;
    }
    if (wanted == WorkoutSessionState.paused) return true;
    if (!await _change(link, plan, StrapWorkoutAction.end)) return false;
    if ((await _state(link))?.isActive ?? true) return false;
    _log('ended after ${plan.activeSec} s');
    return _drop(plan);
  }

  Future<bool> _change(
    BandLink link,
    StrapWorkoutPlan plan,
    StrapWorkoutAction action,
  ) async =>
      await _send(link, strapWorkoutChange(action, plan.activeSec)) == true;

  bool _drop(StrapWorkoutPlan plan) {
    _plans.remove(plan);
    return true;
  }

  Future<StrapWorkoutState?> _state(BandLink link) async {
    final reply = await strapExchange(
      link,
      strapWorkoutEndpoint,
      strapWorkoutStateQuery,
      isReply: isStrapWorkoutReply(strapWorkoutStateQuery.first),
    );
    return reply == null ? null : parseStrapWorkoutState(reply);
  }

  /// Whether the strap accepted [payload]; null when it did not answer.
  Future<bool?> _send(BandLink link, List<int> payload) async {
    final reply = await strapExchange(
      link,
      strapWorkoutEndpoint,
      payload,
      isReply: isStrapWorkoutReply(payload.first),
      timeout: const Duration(seconds: 8),
    );
    return reply == null ? null : strapWorkoutAccepted(reply);
  }

  Future<void> _save() => _store.set(
    storageKey,
    _plans.isEmpty ? null : jsonEncode([for (final p in _plans) p.toJson()]),
  );

  List<StrapWorkoutPlan> _read() {
    final raw = _store.getString(storageKey);
    if (raw == null) return [];
    try {
      return [
        for (final json in jsonDecode(raw) as List)
          StrapWorkoutPlan.fromJson(json as Map<String, dynamic>),
      ];
    } catch (error) {
      _log('stored plans unreadable: $error');
      return [];
    }
  }

  void _log(String message) =>
      AppLogger.instance.log(message, tag: 'strap-workout');

  @override
  void onClose() {
    _retry?.cancel();
    _worker.dispose();
    unawaited(_link.cancel());
    super.onClose();
  }
}
