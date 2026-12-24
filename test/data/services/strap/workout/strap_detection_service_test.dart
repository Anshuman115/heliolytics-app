import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

import '../../../../support/memory_settings.dart';
import '../../../../support/scripted_strap.dart';

void main() {
  test('each choice sends its captured bytes and is kept', () async {
    final link = ScriptedLink(
      (_) => [
        [0x06, 0x01],
      ],
    );
    final service = StrapDetectionService(testSettings, ScriptedBand(link));
    expect(service.enabled.value, isNull);

    await service.setEnabled(false);
    await service.setEnabled(true);
    for (final value in StrapDetectionSensitivity.values) {
      await service.setSensitivity(value);
    }

    expect(link.sent, [
      '05 09 01 00 01 40 11 00',
      '05 09 01 00 01 40 11 01 df',
      '05 09 01 00 01 42 10 00',
      '05 09 01 00 01 42 10 01',
      '05 09 01 00 01 42 10 02',
    ]);
    final reopened = StrapDetectionService(testSettings, ScriptedBand(link));
    expect(reopened.enabled.value, isTrue);
    expect(reopened.sensitivity.value, StrapDetectionSensitivity.low);
    await reopened.forgetStrap();
    expect(
      StrapDetectionService(testSettings, ScriptedBand(link)).enabled.value,
      isNull,
    );
  });

  test(
    'a refused, unanswered or unreachable write keeps the old value',
    () async {
      final link = ScriptedLink(
        (_) => [
          [0x06, 0x01],
        ],
      );
      final band = ScriptedBand(link);
      final service = StrapDetectionService(testSettings, band);
      await service.setEnabled(true);

      for (final reply in [
        [
          [0x06, 0x00],
        ],
        null,
      ]) {
        link.reply = (_) => reply;
        await expectLater(
          service.setEnabled(false),
          throwsA(isA<StrapDetectionFailure>()),
        );
      }
      band.drop();
      await expectLater(
        service.setEnabled(false),
        throwsA(isA<StrapDetectionFailure>()),
      );
      expect(service.enabled.value, isTrue);
    },
  );
}
