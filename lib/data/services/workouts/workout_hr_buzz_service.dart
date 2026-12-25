import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';

/// Buzzes the strap once when the heart rate stays above the sport's limit
/// during a workout, and not again until it has been back at or below it.
class WorkoutHrBuzzService extends GetxService {
  WorkoutHrBuzzService({
    required BandSessionService band,
    required Rx<LiveHrState> live,
    required Rx<WorkoutRecording?> recording,
    required WorkoutSetupStorage setups,
  }) : _band = band,
       _recording = recording,
       _setups = setups {
    _worker = ever(live, (state) => unawaited(_onLive(state)));
  }

  static const Duration holdFor = Duration(seconds: 10);

  static final VibrationPattern pattern = VibrationPattern.tryFrom(const [
    400, 200, 400, 200, 400, 200, //
  ])!;

  final BandSessionService _band;
  final Rx<WorkoutRecording?> _recording;
  final WorkoutSetupStorage _setups;
  final VibrationPatternService _patterns = VibrationPatternService(log: _log);
  late final Worker _worker;

  String? _clientId;
  DateTime? _aboveSince;
  bool _buzzed = false;

  Future<void> _onLive(LiveHrState live) async {
    final workout = _recording.value;
    if (workout?.clientId != _clientId) {
      _clientId = workout?.clientId;
      _aboveSince = null;
      _buzzed = false;
    }
    final session = workout?.session;
    final bpm = live.bpm;
    final at = live.sampledAt;
    if (session?.state != WorkoutSessionState.recording ||
        !live.isLive ||
        bpm == null ||
        at == null) {
      _aboveSince = null;
      return;
    }
    final limit = (await _setups.read(session!.sportId))?.buzzAbove;
    if (limit == null || bpm <= limit) {
      _aboveSince = null;
      _buzzed = false;
      return;
    }
    final since = _aboveSince ??= at;
    if (_buzzed || at.difference(since) < holdFor) return;
    _buzzed = true;
    try {
      await _band.withLink<void>(
        BandSessionOp.motorProof,
        (link) => _patterns.buzz(
          link,
          slot: VibrationSlot.appAlerts,
          pattern: pattern,
        ),
      );
      _log('buzzed: $bpm bpm is above $limit');
    } catch (error) {
      // The next reading tries again.
      _buzzed = false;
      _log('buzz failed: $error');
    }
  }

  static void _log(String message) =>
      AppLogger.instance.log(message, tag: 'workout-buzz');

  @override
  void onClose() {
    _worker.dispose();
    super.onClose();
  }
}
