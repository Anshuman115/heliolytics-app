import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

import '../strap_workout_detection_test_support.dart';

void main() {
  tearDown(Get.reset);

  test('the first tap on an unknown setting turns it on', () async {
    final fixture = DetectionFixture();
    final controller = fixture.put();

    await controller.toggle();

    verify(() => fixture.service.setEnabled(true)).called(1);
    expect(controller.enabled, isTrue);
  });

  test('a second tap while a write runs writes nothing', () async {
    final fixture = DetectionFixture(enabled: true);
    final controller = fixture.put();
    final reply = Completer<void>();
    when(
      () => fixture.service.setEnabled(false),
    ).thenAnswer((_) => reply.future);

    final first = controller.toggle();
    await controller.toggle();
    await controller.pickSensitivity(StrapDetectionSensitivity.low);
    reply.complete();
    await first;

    verify(() => fixture.service.setEnabled(false)).called(1);
    verifyNever(
      () => fixture.service.setSensitivity(StrapDetectionSensitivity.low),
    );
    expect(controller.sending.value, isFalse);
  });

  test('a refused write keeps the old value until a later one lands', () async {
    final fixture = DetectionFixture(
      enabled: true,
      sensitivity: StrapDetectionSensitivity.standard,
    );
    final controller = fixture.put();
    when(
      () => fixture.service.setSensitivity(StrapDetectionSensitivity.high),
    ).thenThrow(const StrapDetectionFailure('The strap is busy.'));

    await controller.pickSensitivity(StrapDetectionSensitivity.high);

    expect(controller.sensitivity, StrapDetectionSensitivity.standard);
    expect(controller.failure.value?.message, 'The strap is busy.');

    await controller.pickSensitivity(StrapDetectionSensitivity.low);

    expect(controller.sensitivity, StrapDetectionSensitivity.low);
    expect(controller.failure.value, isNull);
  });
}
