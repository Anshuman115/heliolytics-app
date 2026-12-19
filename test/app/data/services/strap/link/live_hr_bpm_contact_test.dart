import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/link/live_hr_bpm.dart';

void main() {
  test('contact supported but absent drops the reading', () {
    expect(bpmFromGattNotify([0x04, 72]), isNull);
  });

  test('contact supported and present keeps it', () {
    expect(bpmFromGattNotify([0x06, 72]), 72);
  });

  test('contact unsupported is no observation', () {
    expect(bpmFromGattNotify([0x00, 72]), 72);
  });
}
