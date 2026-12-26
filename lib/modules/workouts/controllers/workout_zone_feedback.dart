import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

/// Vibrates once when the live heart rate has settled in another zone.
///
/// A live workout page makes one and passes it every heart-rate state and
/// recording. Only fresh samples of a running workout count, and only while
/// that page is the one on screen.
class WorkoutZoneFeedback {
  /// How long a new zone must hold before it is felt.
  static const Duration settleTime = Duration(seconds: 10);

  /// The page this belongs to: the route on top when it was made.
  final String _route = Get.currentRoute;

  AppLifecycleListener? _lifecycle;

  /// The running workout and the zones it is measured against.
  (String, Object)? _source;

  int? _zone;
  int? _nextZone;
  DateTime? _nextSince;
  DateTime? _lastAt;

  /// Starts over when the workout pauses, ends or changes, or when its zones
  /// do.
  void onRecording(WorkoutRecording? recording) {
    final source = recording?.session.state == WorkoutSessionState.recording
        ? (recording!.clientId, recording.zones)
        : null;
    if (source == _source) return;
    _source = source;
    reset();
  }

  void onLive(LiveHrState live, WorkoutRecording? recording) {
    onRecording(recording);
    final at = live.sampledAt;
    if (_source == null ||
        !live.isLive ||
        at == null ||
        !AppHaptics.inForeground ||
        Get.currentRoute != _route) {
      reset();
      return;
    }
    _lifecycle ??= AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) reset();
      },
    );
    sample(recording!.zones.model.liveZoneOf(live.bpm), at);
  }

  /// Takes one fresh reading. The first zone is only remembered; after that a
  /// zone that holds for [settleTime] is felt once. A gap longer than a sample
  /// stays fresh starts over.
  void sample(int? zone, DateTime at) {
    final last = _lastAt;
    if (zone == null ||
        last != null &&
            (at.isBefore(last) || at.difference(last) > liveHrFreshnessLimit)) {
      reset();
    }
    if (zone == null) return;
    _lastAt = at;
    final settled = _zone ??= zone;
    if (zone == settled) {
      _nextZone = null;
      return;
    }
    if (zone != _nextZone) {
      _nextZone = zone;
      _nextSince = at;
      return;
    }
    if (at.difference(_nextSince!) < settleTime) return;
    _zone = zone;
    _nextZone = null;
    AppHaptics.light();
  }

  void reset() {
    _zone = null;
    _nextZone = null;
    _nextSince = null;
    _lastAt = null;
  }

  void dispose() => _lifecycle?.dispose();
}
