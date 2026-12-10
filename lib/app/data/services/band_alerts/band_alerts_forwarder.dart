import 'dart:async';

import 'package:heliolytics/app/data/models/band_alert_event.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_notification_service.dart';
import 'package:heliolytics/app/data/models/notification_caps.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';

const int bandAlertsCallPatternRepeatGapMs = 200;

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
  });

  final BandLink link;

  /// Replaced when alerts are re-set-up on the same link.
  NotificationCaps caps;
  final BandAlertsConfig Function() readConfig;
  final void Function(String) setStatus;
  final VibrationPattern Function(String packageId) appPattern;
  final VibrationPattern Function() callPattern;

  final _notify = BandNotificationService(log: _log);
  final _patterns = VibrationPatternService(log: _log);
  StreamSubscription<dynamic>? _sub;
  var _callActive = false;

  static void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_fwd');

  void start() {
    _sub = BandAlertsPlatform.eventStream().listen(
      (raw) => unawaited(_onEvent(raw)),
      onError: (e) => _status('event error: $e'),
    );
    _log('forwarder started');
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _callActive = false;
  }

  void _status(String msg) {
    _log(msg);
    setStatus(msg);
  }

  Future<void> _onEvent(dynamic raw) async {
    if (raw is! Map) return;
    final event = BandAlertEvent.fromMap(raw);
    final config = readConfig();
    if (!config.enabled) {
      _status('ignored — band alerts off');
      return;
    }
    if (!link.isCommsReady) {
      _status('ignored — strap not connected');
      return;
    }

    try {
      switch (event.type) {
        case BandAlertEventType.callRing:
          await _onCallRing(config, event);
        case BandAlertEventType.callEnd:
          // Not gated on forwardCalls: a ring already sent must be cleared
          // even if the user turned call forwarding off mid-call.
          if (!_callActive) return;
          _callActive = false;
          await _notify.sendCallEnd(link);
          _status('Call pattern stopped');
        case BandAlertEventType.appNotification:
          await _forwardAppNotification(config, event);
        case BandAlertEventType.unknown:
          break;
      }
    } catch (e) {
      _status('Forwarding ${event.type.name} failed: $e');
    }
  }

  Future<void> _onCallRing(BandAlertsConfig config, BandAlertEvent event) async {
    if (!config.forwardCalls) {
      _status('ignored call — forward calls off');
      return;
    }
    _callActive = true;
    try {
      await _notify.sendIncomingCall(
        link,
        name: event.callerName,
        number: event.callerNumber,
      );
    } catch (_) {
      _callActive = false;
      rethrow;
    }
    // The call may have ended while the ring was being sent.
    if (!_callActive) return;
    unawaited(_repeatCallPattern());
    final label = event.callerName?.isNotEmpty == true
        ? event.callerName!
        : 'Incoming call';
    _status('Call pattern buzzing: $label');
  }

  Future<void> _forwardAppNotification(
    BandAlertsConfig config,
    BandAlertEvent event,
  ) async {
    final pkg = event.packageId ?? '';
    if (pkg.isEmpty || !config.allowedPackages.contains(pkg)) {
      _status('ignored $pkg — not in allowlist');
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
    final label = event.title?.isNotEmpty == true ? event.title! : pkg;
    if (_callActive) {
      _status('Forwarded: $label (call buzz active)');
      return;
    }
    try {
      await _patterns.buzz(
        link,
        slot: VibrationSlot.appAlerts,
        pattern: appPattern(pkg),
      );
      _status('Pattern buzzed: $label');
    } catch (e) {
      _status('Pattern buzz failed for $label: $e');
    }
  }

  Future<void> _repeatCallPattern() async {
    while (_callActive) {
      final pattern = callPattern();
      try {
        await _patterns.buzz(
          link,
          slot: VibrationSlot.incomingCall,
          pattern: pattern,
        );
      } catch (e) {
        _status('Call pattern failed: $e');
        break;
      }
      if (!_callActive) break;
      await Future<void>.delayed(
        Duration(
          milliseconds: pattern.totalMs + bandAlertsCallPatternRepeatGapMs,
        ),
      );
    }
  }
}
