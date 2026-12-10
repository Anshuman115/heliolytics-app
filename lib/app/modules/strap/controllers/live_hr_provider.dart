import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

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

  /// Bumped by [stopMonitoring] so a start still connecting gives up.
  int _run = 0;

  void _log(String message) => AppLogger.instance.log(message, tag: 'live_hr');

  @override
  LiveHrState build() => const LiveHrState();

  /// Holds the band lease for as long as the stream runs.
  Future<void> startMonitoring() async {
    if (state.isLive || state.isConnecting) return;

    final run = ++_run;
    state = const LiveHrState(isConnecting: true);
    BandLease? lease;
    try {
      lease = await ref
          .read(bandSessionProvider.notifier)
          .open(BandSessionOp.liveHr);
      if (run != _run) return lease.release();
      final bpm = await lease.link.startLiveHeartRate();
      if (run != _run) {
        await lease.link.stopLiveHeartRate();
        return lease.release();
      }
      _bpmSub = bpm.listen(_onBpm);
      _lease = lease;
      lease.onLost(_onLinkLost);
      state = const LiveHrState(isLive: true);
      _log('monitoring started');
    } on BandUnavailable catch (e) {
      _log('skipped — ${e.message}');
      lease?.release();
      if (run == _run) state = LiveHrState(errorMessage: e.message);
    } catch (e) {
      _log('start failed: $e');
      lease?.release();
      if (run == _run) {
        state = const LiveHrState(
          errorMessage: 'Live heart rate could not start.',
        );
      }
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
    _run++;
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

  Future<void> _onLinkLost() async {
    final lease = _lease;
    if (lease == null) return;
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
