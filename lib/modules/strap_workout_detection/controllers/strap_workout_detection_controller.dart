import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

/// Strap › Workout detection: each tap is one write to the strap.
class StrapWorkoutDetectionController extends GetxController {
  StrapWorkoutDetectionController({required StrapDetectionService detection})
    : _detection = detection;

  static const String _logTag = 'workout_detection';

  final StrapDetectionService _detection;

  /// True while a write runs.
  final RxBool sending = false.obs;

  /// The last write's failure; [message] is null when the service gave none.
  final Rxn<({String? message})> failure = Rxn();

  /// The last switch value the strap accepted; null before the first one.
  bool? get enabled => _detection.enabled.value;

  /// The last sensitivity the strap accepted; null before the first one.
  StrapDetectionSensitivity? get sensitivity => _detection.sensitivity.value;

  Future<void> toggle() =>
      _write(() => _detection.setEnabled(!(enabled ?? false)));

  Future<void> pickSensitivity(StrapDetectionSensitivity value) async {
    if (value == sensitivity) return;
    await _write(() => _detection.setSensitivity(value));
  }

  Future<void> _write(Future<void> Function() write) async {
    if (sending.value) return;
    sending.value = true;
    failure.value = null;
    try {
      await write();
    } on StrapDetectionFailure catch (error) {
      failure.value = (message: error.message);
    } catch (error) {
      AppLogger.instance.log(
        'Workout detection write failed',
        tag: _logTag,
        error: error,
      );
      failure.value = (message: null);
    } finally {
      sending.value = false;
    }
  }
}
