import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/modules/strap_workout_detection/controllers/strap_workout_detection_controller.dart';

class MockDetection extends Mock implements StrapDetectionService {}

/// A detection service whose stored values move only when a write lands.
class DetectionFixture {
  DetectionFixture({bool? enabled, StrapDetectionSensitivity? sensitivity})
    : enabledRx = Rxn(enabled),
      sensitivityRx = Rxn(sensitivity) {
    registerFallbackValue(StrapDetectionSensitivity.standard);
    when(() => service.enabled).thenReturn(enabledRx);
    when(() => service.sensitivity).thenReturn(sensitivityRx);
    when(() => service.setEnabled(any())).thenAnswer((call) async {
      enabledRx.value = call.positionalArguments.first as bool;
    });
    when(() => service.setSensitivity(any())).thenAnswer((call) async {
      sensitivityRx.value =
          call.positionalArguments.first as StrapDetectionSensitivity;
    });
  }

  final MockDetection service = MockDetection();
  final Rxn<bool> enabledRx;
  final Rxn<StrapDetectionSensitivity> sensitivityRx;

  StrapWorkoutDetectionController put() =>
      Get.put(StrapWorkoutDetectionController(detection: service));
}
