import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_lock.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

void main() {
  test('an idle strap admits any operation', () {
    for (final op in BandSessionOp.values) {
      expect(blockedReason(op, BandSessionOp.none), isNull);
    }
  });

  test('a running sync blocks live HR with its own reason', () {
    expect(
      blockedReason(BandSessionOp.liveHr, BandSessionOp.sync),
      'Wait for sync to finish before live HR',
    );
  });

  test('same strap-config operation cannot be admitted twice', () {
    expect(
      blockedReason(BandSessionOp.strapConfig, BandSessionOp.strapConfig),
      isNotNull,
    );
  });
}
