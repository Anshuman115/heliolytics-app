import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// The reasons of a start and a link that failed without one of their own.
const String liveHrStartFailedMessage = 'Live heart rate could not start.';
const String liveHrLostMessage =
    'Strap disconnected. Live heart rate stopped.';

/// A live sample older than this is no longer labelled live.
const Duration liveHrFreshnessLimit = Duration(seconds: 10);

/// How often the freshness timer checks the age of the current sample.
const Duration liveHrFreshnessCheckInterval = Duration(seconds: 2);

const int liveHrSampleBufferMax = 60;

enum LiveHrPhase {
  /// Not monitoring. [LiveHrState.errorMessage] may explain why a start failed
  /// or why the link was lost.
  idle,

  /// Taking the lease and opening the strap stream.
  starting,

  /// Streaming, but no valid sample has arrived yet in this run.
  waiting,

  /// The newest sample is no more than [liveHrFreshnessLimit] old.
  fresh,

  /// Monitoring is still running, but the newest sample expired.
  stale,
}

class LiveHrSample {
  final int bpm;
  final DateTime at;

  const LiveHrSample({required this.bpm, required this.at});
}

class LiveHrState {
  final LiveHrPhase phase;

  /// The newest valid sample of the current run. Kept after expiry so a screen
  /// can show it with its timestamp instead of calling it live.
  final int? bpm;
  final DateTime? sampledAt;
  final List<LiveHrSample> recentSamples;

  /// Why live heart rate is not running, when a start failed or the strap
  /// dropped. Cleared by the next start.
  final String? errorMessage;

  const LiveHrState({
    this.phase = LiveHrPhase.idle,
    this.bpm,
    this.sampledAt,
    this.recentSamples = const [],
    this.errorMessage,
  });

  bool get isConnecting => phase == LiveHrPhase.starting;

  bool get isMonitoring => phase != LiveHrPhase.idle;

  /// True only while a sample of the current run is fresh.
  bool get isLive => phase == LiveHrPhase.fresh;

  bool get isWaiting => phase == LiveHrPhase.waiting;

  bool get isStale => phase == LiveHrPhase.stale;
}

/// Owns the live heart-rate run: the band lease, the sample stream, the
/// freshness clock and all teardown.
class LiveHrService extends GetxService {
  LiveHrService({required BandSessionService band, DateTime Function()? now})
    : _band = band,
      _now = now ?? DateTime.now;

  final BandSessionService _band;
  final DateTime Function() _now;

  final Rx<LiveHrState> state = Rx<LiveHrState>(const LiveHrState());

  StreamSubscription<int>? _bpmSub;
  BandLease? _lease;
  Timer? _freshness;

  /// Bumped by every start, stop, loss and close so work from an older run
  /// cannot update the state.
  int _run = 0;

  void _log(String message) => AppLogger.instance.log(message, tag: 'live_hr');

  /// Whether the freshness check is still scheduled.
  @visibleForTesting
  bool get hasFreshnessTimer => _freshness?.isActive ?? false;

  /// Publishes [next]. The value is stored before observers hear of it, so an
  /// observer that throws (a widget marked dirty mid-build, for example) must
  /// not abort the run's bookkeeping: the failure is logged and swallowed.
  void _publish(LiveHrState next) {
    try {
      state.value = next;
    } catch (e) {
      _log('state observer failed: $e');
    }
  }

  /// Releases [lease] without letting a throwing lock observer skip the rest
  /// of the teardown. The lock is already free when the observer throws.
  void _release(BandLease? lease) {
    try {
      lease?.release();
    } catch (e) {
      _log('release observer failed: $e');
    }
  }

  /// The strap may connect again: the owner asked for heart rate by hand.
  void endOwnerHold() => _band.endOwnerHold();

  /// Starts a run. Calling it while a run is starting, waiting or fresh does
  /// nothing. A stale run has stopped hearing the strap, so it is ended and a
  /// new one is started.
  Future<void> startMonitoring() async {
    final stale = state.value.isStale;
    if (state.value.isMonitoring && !stale) return;

    // Stopping bumps the run and publishes idle before its first await.
    final stopped = stale ? stopMonitoring() : null;
    final run = ++_run;
    _publish(const LiveHrState(phase: LiveHrPhase.starting));
    BandLease? lease;
    try {
      if (stopped != null) {
        await stopped;
        if (run != _run) return;
      }
      final opened = await _band.open(BandSessionOp.liveHr);
      lease = opened;
      if (run != _run) {
        _release(opened);
        return;
      }
      // A turn for the start writes only: the run lasts for hours, and other
      // operations use the link meanwhile.
      final bpm = await _band.inTurn(opened.link.startLiveHeartRate);
      if (run != _run) {
        await _band.inTurn(opened.link.stopLiveHeartRate);
        _release(opened);
        return;
      }
      _bpmSub = bpm.listen((value) => _onBpm(run, value));
      _lease = opened;
      opened.onLost(() => _onLinkLost(run, opened));
      _freshness = Timer.periodic(
        liveHrFreshnessCheckInterval,
        (_) => _checkFreshness(run),
      );
      _publish(const LiveHrState(phase: LiveHrPhase.waiting));
      _log('monitoring started');
    } on BandUnavailable catch (e) {
      _log('skipped — ${e.message}');
      _release(lease);
      if (run == _run) {
        _publish(LiveHrState(phase: LiveHrPhase.idle, errorMessage: e.message));
      }
    } catch (e) {
      _log('start failed: $e');
      _release(lease);
      if (run == _run) {
        _publish(
          const LiveHrState(
            phase: LiveHrPhase.idle,
            errorMessage: liveHrStartFailedMessage,
          ),
        );
      }
    }
  }

  void _onBpm(int run, int bpm) {
    if (run != _run) return;
    final at = _now();
    final next = [
      ...state.value.recentSamples,
      LiveHrSample(bpm: bpm, at: at),
    ];
    if (next.length > liveHrSampleBufferMax) {
      next.removeRange(0, next.length - liveHrSampleBufferMax);
    }
    state.value = LiveHrState(
      phase: LiveHrPhase.fresh,
      bpm: bpm,
      sampledAt: at,
      recentSamples: next,
    );
  }

  void _checkFreshness(int run) {
    if (run != _run) return;
    final current = state.value;
    final sampledAt = current.sampledAt;
    if (current.phase != LiveHrPhase.fresh || sampledAt == null) return;
    if (_now().difference(sampledAt) < liveHrFreshnessLimit) return;
    state.value = LiveHrState(
      phase: LiveHrPhase.stale,
      bpm: current.bpm,
      sampledAt: sampledAt,
      recentSamples: current.recentSamples,
    );
    _log('live HR sample expired');
  }

  /// Stops the run and clears its value, samples and timers.
  Future<void> stopMonitoring() async {
    _run++;
    _freshness?.cancel();
    _freshness = null;
    final sub = _bpmSub;
    _bpmSub = null;
    unawaited(sub?.cancel());
    final lease = _lease;
    _lease = null;
    state.value = const LiveHrState();
    if (lease != null) {
      try {
        await _band.inTurn(lease.link.stopLiveHeartRate);
      } catch (e) {
        _log('stop failed: $e');
      }
      lease.release();
    }
    _log('monitoring stopped');
  }

  void _onLinkLost(int run, BandLease lease) {
    if (run != _run || !identical(_lease, lease)) return;
    _run++;
    _lease = null;
    _freshness?.cancel();
    _freshness = null;
    final sub = _bpmSub;
    _bpmSub = null;
    unawaited(sub?.cancel());
    lease.release();
    state.value = const LiveHrState(
      phase: LiveHrPhase.idle,
      errorMessage: liveHrLostMessage,
    );
    // The link is already down, so this cancels the stream without a write.
    unawaited(lease.link.stopLiveHeartRate());
    _log('link lost — monitoring stopped');
  }

  @override
  void onClose() {
    _run++;
    _freshness?.cancel();
    _freshness = null;
    unawaited(_bpmSub?.cancel());
    _bpmSub = null;
    final lease = _lease;
    _lease = null;
    if (lease != null) {
      unawaited(lease.link.stopLiveHeartRate());
      lease.release();
    }
    state.value = const LiveHrState();
    state.close();
    super.onClose();
  }
}
