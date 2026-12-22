import 'dart:async';

import 'package:heliolytics/data/models/band_alert_event.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/data/services/band_alerts/band_notification_service.dart';
import 'package:heliolytics/data/models/notification_caps.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';

const int bandAlertsCallPatternRepeatGapMs = 200;

/// An event older than this is dropped instead of replayed.
const int bandAlertsEventMaxAgeMs = 5000;

/// A ringing call waits this long for the strap to connect before the buzz is
/// abandoned.
const Duration bandAlertsCallConnectWait = Duration(seconds: 15);

/// How often the ring path rechecks the link while it waits.
const Duration bandAlertsLinkPollInterval = Duration(milliseconds: 500);

/// A call buzz stops after this long when no call end arrives.
const Duration bandAlertsCallWatchdog = Duration(seconds: 60);

/// How long a finishing call waits for its last write before the end command.
const Duration bandAlertsCallWriteWait = Duration(seconds: 2);

/// One ringing call. Created per call so a late callback from an earlier call
/// can never stop or extend a newer one.
class _CallRun {
  final Set<String> sources = <String>{};
  bool stopped = false;
  Future<void>? inFlight;

  bool get isRinging => sources.isNotEmpty && !stopped;
}

/// Forwards Android phone/notification events to [link], which band alerts
/// hold for as long as the forwarder runs.
class BandAlertsForwarder {
  BandAlertsForwarder({
    required this.link,
    required this.caps,
    required this.readConfig,
    required this.setStatus,
    required this.appPattern,
    required this.callPattern,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final BandLink link;

  /// Replaced when alerts are re-set-up on the same link.
  NotificationCaps caps;
  final BandAlertsConfig Function() readConfig;
  final void Function(String) setStatus;
  final VibrationPattern Function(String packageId) appPattern;
  final VibrationPattern Function() callPattern;
  final DateTime Function() _now;

  final _notify = BandNotificationService(log: _log);
  final _patterns = VibrationPatternService(log: _log);
  StreamSubscription<dynamic>? _sub;

  /// Events and call endings run one at a time, so an end command is never
  /// overtaken by the ring it stops.
  Future<void> _tail = Future.value();

  bool _stopped = false;
  _CallRun? _callRun;
  Timer? _pulseTimer;
  Completer<void>? _pulseGap;
  Timer? _watchdog;

  /// True while a call is buzzing on the strap.
  bool get inCall => _callRun != null;

  static void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_fwd');

  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  void start() {
    if (_sub != null) return;
    _stopped = false;
    _sub = BandAlertsPlatform.eventStream().listen(
      (raw) => unawaited(handleRaw(raw)),
      onError: (e) => _status('event error: $e'),
    );
    _log('forwarder started');
  }

  /// Stops everything this forwarder holds. With [endCall], a ringing call
  /// also gets its end command while the link is still usable.
  Future<void> stop({bool endCall = false}) async {
    _stopped = true;
    await _sub?.cancel();
    _sub = null;
    if (endCall) {
      await _finishCall('Call pattern stopped');
    } else {
      final run = _callRun;
      _callRun = null;
      if (run != null) {
        run.stopped = true;
        run.sources.clear();
      }
      _cancelCallTimers();
    }
    try {
      await _tail.timeout(bandAlertsCallWriteWait);
    } on TimeoutException {
      _log('forwarder stop timed out waiting for a write');
    }
  }

  /// Handles one raw platform event.
  Future<void> handleRaw(dynamic raw) async {
    if (raw is! Map) return;
    await handle(BandAlertEvent.fromMap(raw));
  }

  /// Handles one event. Exposed so the forwarder can be driven directly.
  Future<void> handle(BandAlertEvent event) => _serial(() => _onEvent(event));

  void _status(String msg) {
    _log(msg);
    setStatus(msg);
  }

  Future<void> _onEvent(BandAlertEvent event) async {
    if (_stopped || event.type == BandAlertEventType.unknown) return;

    final age = _ageMs(event);
    if (age != null && age > bandAlertsEventMaxAgeMs) {
      _status('dropped ${event.type.name} — stale');
      return;
    }

    final config = readConfig();
    if (!config.enabled) {
      if (event.type == BandAlertEventType.callEnd ||
          event.type == BandAlertEventType.callAnswered) {
        await _finishCall('Call pattern stopped');
      }
      _status('ignored ${event.type.name} — band alerts off');
      return;
    }

    try {
      switch (event.type) {
        case BandAlertEventType.callRing:
          await _onCallRing(config, event);
        case BandAlertEventType.callAnswered:
          await _finishCall('Call pattern stopped — answered');
        case BandAlertEventType.callEnd:
          await _onCallEnd(event);
        case BandAlertEventType.appNotification:
          await _forwardAppNotification(config, event);
        case BandAlertEventType.unknown:
          break;
      }
    } catch (e) {
      _status('Forwarding ${event.type.name} failed');
      _log('✗ forwarding ${event.type.name} failed: $e');
    }
  }

  int? _ageMs(BandAlertEvent event) {
    final at = event.emittedAtMillis;
    if (at == null) return null;
    final age = _now().millisecondsSinceEpoch - at;
    if (age < 0) return 0;
    return age;
  }

  String _sourceOf(BandAlertEvent event) {
    final source = event.source;
    if (source != null && source.isNotEmpty) return source;
    final pkg = event.packageId;
    if (pkg != null && pkg.isNotEmpty) return pkg;
    return 'phone';
  }

  Future<void> _onCallRing(
    BandAlertsConfig config,
    BandAlertEvent event,
  ) async {
    final source = _sourceOf(event);
    final ringing = _callRun;
    if (ringing != null) {
      // A second listener saw the same call: join the run, do not buzz twice.
      ringing.sources.add(source);
      return;
    }
    if (!config.forwardCalls) {
      _status('ignored call — forward calls off');
      return;
    }
    if (!await _waitForLink()) {
      _status('dropped call — strap not connected');
      return;
    }
    if (_stopped) return;
    if (_callRun != null) {
      _callRun!.sources.add(source);
      return;
    }
    final latest = readConfig();
    if (!latest.enabled || !latest.forwardCalls) return;

    final run = _CallRun()..sources.add(source);
    _callRun = run;
    try {
      await _track(run, () => _notify.sendIncomingCall(
        link,
        name: event.callerName,
        number: event.callerNumber,
      ));
    } catch (e) {
      _log('✗ call ring send failed: $e');
      if (identical(_callRun, run)) _callRun = null;
      _cancelCallTimers();
      _status('Call pattern failed');
      return;
    }
    // The call may have ended while the ring was being sent.
    if (!identical(_callRun, run) || !run.isRinging) return;

    unawaited(_pulse(run));
    _watchdog?.cancel();
    _watchdog = Timer(bandAlertsCallWatchdog, () {
      if (identical(_callRun, run)) {
        unawaited(_serial(() => _finishCall('Call pattern stopped — time limit')));
      }
    });
    _status('Call pattern buzzing');
  }

  Future<void> _onCallEnd(BandAlertEvent event) async {
    final run = _callRun;
    if (run == null || !run.isRinging) return;
    final source = event.source;
    if (source == null || source.isEmpty) {
      await _finishCall('Call pattern stopped');
      return;
    }
    run.sources.remove(source);
    if (run.sources.isEmpty) await _finishCall('Call pattern stopped');
  }

  /// Stops the current call run and sends the end command while the link is
  /// usable. A run that is already stopped is left alone.
  Future<void> _finishCall(String status) async {
    final run = _callRun;
    if (run == null) return;
    _callRun = null;
    run.stopped = true;
    run.sources.clear();
    _cancelCallTimers();

    final pending = run.inFlight;
    if (pending != null) {
      try {
        await pending.timeout(bandAlertsCallWriteWait);
      } catch (_) {
        // A failed write already retired the link.
      }
    }
    if (link.isCommsReady) {
      try {
        await _notify.sendCallEnd(link);
      } catch (e) {
        _log('✗ call end send failed: $e');
      }
    }
    _status(status);
  }

  Future<void> _pulse(_CallRun run) async {
    while (identical(_callRun, run) && run.isRinging) {
      final pattern = callPattern();
      try {
        await _track(run, () => _patterns.buzz(
          link,
          slot: VibrationSlot.incomingCall,
          pattern: pattern,
        ));
      } catch (e) {
        _log('✗ call pattern send failed: $e');
        if (identical(_callRun, run)) {
          _callRun = null;
          run.stopped = true;
          run.sources.clear();
          _cancelCallTimers();
          _status('Call pattern failed');
        }
        return;
      }
      if (!identical(_callRun, run) || !run.isRinging) return;

      final gap = Completer<void>();
      _pulseGap = gap;
      _pulseTimer = Timer(
        Duration(
          milliseconds: pattern.totalMs + bandAlertsCallPatternRepeatGapMs,
        ),
        () {
          if (!gap.isCompleted) gap.complete();
        },
      );
      await gap.future;
      if (identical(_pulseGap, gap)) _pulseGap = null;
      if (!identical(_callRun, run) || !run.isRinging) return;
    }
  }

  Future<void> _track(_CallRun run, Future<void> Function() send) async {
    final future = send();
    run.inFlight = future;
    try {
      await future;
    } finally {
      if (identical(run.inFlight, future)) run.inFlight = null;
    }
  }

  void _cancelCallTimers() {
    _pulseTimer?.cancel();
    _pulseTimer = null;
    final gap = _pulseGap;
    _pulseGap = null;
    if (gap != null && !gap.isCompleted) gap.complete();
    _watchdog?.cancel();
    _watchdog = null;
  }

  /// Waits up to [bandAlertsCallConnectWait] for the link. Notifications never
  /// wait; only a ringing call may.
  Future<bool> _waitForLink() async {
    if (link.isCommsReady) return true;
    var waited = Duration.zero;
    while (waited < bandAlertsCallConnectWait) {
      await Future<void>.delayed(bandAlertsLinkPollInterval);
      waited += bandAlertsLinkPollInterval;
      if (link.isCommsReady) return true;
    }
    return link.isCommsReady;
  }

  Future<void> _forwardAppNotification(
    BandAlertsConfig config,
    BandAlertEvent event,
  ) async {
    final pkg = event.packageId ?? '';
    if (pkg.isEmpty || !config.allowedPackages.contains(pkg)) {
      _status('ignored ${pkg.isEmpty ? 'notification' : pkg} — not in allowlist');
      return;
    }
    if (!link.isCommsReady) {
      // Ordinary notifications are never queued for a reconnect.
      _status('dropped ${_appLabel(pkg)} — strap not connected');
      return;
    }
    final id = event.notificationId ?? pkg.hashCode;
    await _notify.sendAppNotification(
      link,
      id: id,
      packageId: pkg,
      title: event.title,
      body: event.body,
      appName: bandAlertsSuggestedApps[pkg],
      caps: caps,
    );
    final label = _appLabel(pkg);
    if (_callRun?.isRinging ?? false) {
      _status('Forwarded $label (call buzz active)');
      return;
    }
    try {
      await _patterns.buzz(
        link,
        slot: VibrationSlot.appAlerts,
        pattern: appPattern(pkg),
      );
      _status('Pattern buzzed $label');
    } catch (e) {
      _log('✗ pattern buzz failed: $e');
      _status('Pattern buzz failed for $label');
    }
  }

  String _appLabel(String pkg) => bandAlertsSuggestedApps[pkg] ?? pkg;
}
