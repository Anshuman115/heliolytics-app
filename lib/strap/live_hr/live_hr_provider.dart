import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

const int liveHrSampleBufferMax = 60;

class LiveHrSample {
  final int bpm;
  final DateTime at;

  const LiveHrSample({required this.bpm, required this.at});
}

class LiveHrState {
  final int? bpm;
  final bool isLive;
  final bool isConnecting;
  final DateTime? sampledAt;
  final List<LiveHrSample> recentSamples;

  /// Why live heart rate is not running, when a start failed or the strap
  /// dropped. Cleared by the next start.
  final String? errorMessage;

  const LiveHrState({
    this.bpm,
    this.isLive = false,
    this.isConnecting = false,
    this.sampledAt,
    this.recentSamples = const [],
    this.errorMessage,
  });

  LiveHrState copyWith({
    int? bpm,
    bool? isLive,
    bool? isConnecting,
    DateTime? sampledAt,
    List<LiveHrSample>? recentSamples,
  }) => LiveHrState(
    bpm: bpm ?? this.bpm,
    isLive: isLive ?? this.isLive,
    isConnecting: isConnecting ?? this.isConnecting,
    sampledAt: sampledAt ?? this.sampledAt,
    recentSamples: recentSamples ?? this.recentSamples,
  );
}

final liveHrProvider = NotifierProvider<LiveHrNotifier, LiveHrState>(
  LiveHrNotifier.new,
);

class LiveHrNotifier extends Notifier<LiveHrState> {
  StreamSubscription<int>? _bpmSub;
  BandLease? _lease;

  void _log(String message) => AppLogger.instance.log(message, tag: 'live_hr');

  @override
  LiveHrState build() => const LiveHrState();

  /// Holds the band lease for as long as the stream runs.
  Future<void> startMonitoring() async {
    if (state.isLive || state.isConnecting) return;

    state = const LiveHrState(isConnecting: true);
    BandLease? lease;
    try {
      lease = await ref
          .read(bandSessionProvider.notifier)
          .open(BandSessionOp.liveHr);
      final bpm = await lease.link.startLiveHeartRate();
      _bpmSub = bpm.listen(_onBpm);
      _lease = lease;
      final held = lease;
      unawaited(held.lost.then((_) => _onLinkLost(held)));
      state = const LiveHrState(isLive: true);
      _log('monitoring started');
    } on BandUnavailable catch (e) {
      _log('skipped — ${e.message}');
      state = LiveHrState(errorMessage: e.message);
      lease?.release();
    } catch (e) {
      _log('start failed: $e');
      state = const LiveHrState(
        errorMessage: 'Live heart rate could not start.',
      );
      lease?.release();
    }
  }

  void _onBpm(int bpm) {
    final at = DateTime.now();
    final next = [...state.recentSamples, LiveHrSample(bpm: bpm, at: at)];
    if (next.length > liveHrSampleBufferMax) {
      next.removeRange(0, next.length - liveHrSampleBufferMax);
    }
    state = state.copyWith(bpm: bpm, sampledAt: at, recentSamples: next);
  }

  Future<void> stopMonitoring() async {
    await _bpmSub?.cancel();
    _bpmSub = null;
    final lease = _lease;
    _lease = null;
    if (lease != null) {
      try {
        await lease.link.stopLiveHeartRate();
      } catch (e) {
        _log('stop failed: $e');
      }
      lease.release();
    }
    state = const LiveHrState();
    _log('monitoring stopped');
  }

  Future<void> _onLinkLost(BandLease lease) async {
    if (!identical(_lease, lease)) return;
    _lease = null;
    await _bpmSub?.cancel();
    _bpmSub = null;
    lease.release();
    state = const LiveHrState(
      errorMessage: 'Strap disconnected. Live heart rate stopped.',
    );
    _log('link lost — monitoring stopped');
  }
}
