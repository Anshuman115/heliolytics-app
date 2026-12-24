import 'dart:async';
import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

sealed class BandConnectResult {
  const BandConnectResult();
}

final class BandConnected extends BandConnectResult {
  const BandConnected(this.link);
  final BandLink link;
}

final class BandConnectFailed extends BandConnectResult {
  const BandConnectFailed(this.failure, {this.strapInRange = false});
  final BandFailure failure;

  /// True when the strap accepted the connection and did not go out of range,
  /// so a low-power connect would reach it again at once and fail again.
  final bool strapInRange;
}

typedef _AttemptResult = ({
  BandConnectResult result,

  /// The failure may be retried once.
  bool retry,

  /// The strap went out of range during the attempt.
  bool wentSilent,
});

class BandSession {
  BandSession({
    BandLink Function(void Function(String) log)? createLink,
    Future<void> Function(Duration)? delay,
  }) : _createLink = createLink ?? BandLink.new,
       _delay = delay ?? Future<void>.delayed;

  final BandLink Function(void Function(String) log) _createLink;
  final Future<void> Function(Duration) _delay;

  BandLink? _link;

  /// Bumped by every [connect] and [disconnect]; an attempt whose number is
  /// no longer current was cancelled and must not hand out its link.
  int _generation = 0;

  /// The latest attempt, errors swallowed; the next attempt starts after it
  /// (including its cleanup) so only one physical client exists at a time.
  Future<void> _settled = Future<void>.value();

  BandLink? get link => _link;
  bool get isReady => _link?.isCommsReady ?? false;

  /// Called with each step of a connection attempt. The link reports the
  /// switch from opening the Bluetooth link to checking the auth key.
  void Function(BandConnectPhase)? onPhase;

  void _log(String msg) => AppLogger.instance.log(msg, tag: 'band_session');

  /// Replaces the current link with a freshly authenticated one, retrying
  /// once for an unreachable strap or a protocol failure.
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) => _begin((gen) => _run(gen, mac, authKey));

  /// Replaces the current link with one that waits, without a time limit and
  /// in the phone's low-power mode, until the strap is in range.
  ///
  /// [onReturned] runs each time the strap is back, before its handshake. A
  /// handshake that fails is retried once. A strap that goes out of range
  /// during its handshake is waited for again: the next try then needs the
  /// strap to come back, so it cannot repeat fast. [onTryFailed] reports each
  /// failed try that another try follows.
  Future<BandConnectResult> connectWhenInRange({
    required String mac,
    required Uint8List authKey,
    required void Function() onReturned,
    required void Function(BandConnectFailed) onTryFailed,
  }) => _begin((gen) async {
    var phase = BandConnectPhase.connecting;
    while (true) {
      final (:result, :retry, :wentSilent) = await _attempt(
        gen,
        mac,
        authKey,
        start: phase,
        onReturned: onReturned,
      );
      if (gen != _generation || result is! BandConnectFailed) return result;
      if (wentSilent) {
        phase = BandConnectPhase.connecting;
      } else if (retry && phase == BandConnectPhase.connecting) {
        phase = BandConnectPhase.retrying;
      } else {
        return result;
      }
      onTryFailed(result);
      await _delay(const Duration(seconds: 1));
      if (gen != _generation) return _interrupted;
    }
  });

  Future<BandConnectResult> _begin(
    Future<BandConnectResult> Function(int gen) run,
  ) {
    final gen = ++_generation;
    // Closes the superseded link at once, before the new attempt starts.
    final dropping = _drop();
    final previous = _settled;
    Future<BandConnectResult> runAfterPrevious() async {
      await dropping;
      await previous;
      return gen == _generation ? await run(gen) : _interrupted;
    }

    final attempt = runAfterPrevious();
    _settled = attempt.then<void>((_) {}, onError: (Object _) {});
    return attempt;
  }

  static const _interrupted = BandConnectFailed(BandFailure.interrupted);

  Future<BandConnectResult> _run(int gen, String mac, Uint8List authKey) async {
    final first = await _attempt(
      gen,
      mac,
      authKey,
      start: BandConnectPhase.connecting,
    );
    if (!first.retry) return first.result;
    _log('• connect/auth retry');
    if (gen == _generation) onPhase?.call(BandConnectPhase.retrying);
    await _delay(const Duration(seconds: 1));
    if (gen != _generation) return _interrupted;
    final second = await _attempt(
      gen,
      mac,
      authKey,
      start: BandConnectPhase.retrying,
    );
    return second.result;
  }

  /// One link attempt. With [onReturned] it waits for the strap in low-power
  /// mode, and the attempt's phases start when the strap is back.
  Future<_AttemptResult> _attempt(
    int gen,
    String mac,
    Uint8List authKey, {
    required BandConnectPhase start,
    void Function()? onReturned,
  }) async {
    if (gen == _generation && onReturned == null) onPhase?.call(start);
    final link = _createLink(_log);
    if (onReturned != null) {
      link.onInRange = () {
        if (gen != _generation) return;
        onReturned();
        onPhase?.call(start);
      };
    }
    if (gen == _generation) {
      link.phaseTap = (phase) {
        if (gen == _generation) onPhase?.call(phase);
      };
    }
    _link = link;
    BandFailure? failure;
    var threw = false;
    try {
      failure = await link.connectAndAuth(mac: mac, authKey: authKey);
    } catch (e) {
      _log('✗ connect: $e');
      failure = BandFailure.unreachable;
      threw = true;
    }

    if (gen != _generation) {
      await _discard(link);
      return (result: _interrupted, retry: false, wentSilent: false);
    }
    if (failure == null && !link.isCommsReady) {
      failure = BandFailure.unreachable;
    }
    if (failure != null) {
      await _discard(link);
      final retry =
          !threw &&
          (failure == BandFailure.unreachable ||
              failure == BandFailure.protocol);
      return (
        result: BandConnectFailed(
          failure,
          strapInRange: link.strapAnswered && !link.wentSilent,
        ),
        retry: retry,
        wentSilent: link.wentSilent,
      );
    }
    return (result: BandConnected(link), retry: false, wentSilent: false);
  }

  /// Disconnects [link] only; the current link may already be a newer one.
  Future<void> _discard(BandLink link) async {
    try {
      await link.disconnect();
    } catch (e) {
      _log('• disconnect error: $e');
    }
    if (identical(_link, link)) _link = null;
  }

  Future<void> disconnect() {
    _generation++;
    return _drop();
  }

  Future<void> _drop() async {
    final link = _link;
    _link = null;
    if (link == null) return;
    try {
      await link.disconnect();
      _log('• disconnected');
    } catch (e) {
      _log('• disconnect error: $e');
    }
  }
}
