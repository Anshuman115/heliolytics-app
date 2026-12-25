import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/utils/activity_origin.dart';
import 'package:heliolytics/core/utils/activity_origin_copy.dart';

void main() {
  group('activityOrigin', () {
    test('reads the backend id families', () {
      expect(activityOrigin(id: 'man_0123456789abcdef'), ActivityOrigin.manual);
      expect(activityOrigin(id: 'act_0123456789abcdef'), ActivityOrigin.phone);
      expect(activityOrigin(id: 'w1733000000'), ActivityOrigin.strap);
      expect(activityOrigin(id: 'u1733000000'), ActivityOrigin.auto);
    });

    test('unknown, absent and malformed ids are generic', () {
      for (final id in <String?>[
        null,
        '',
        '  ',
        'act_01J',
        'man_0123456789ABCDEF',
        'man_0123456789abcde',
        'man_0123456789abcdef0',
        'w',
        'u-1',
        'u12a',
        'act-0123456789abcdef',
      ]) {
        expect(activityOrigin(id: id), ActivityOrigin.generic, reason: '$id');
      }
    });

    test('a local phone copy is phone even without an id', () {
      expect(activityOrigin(localPhoneCopy: true), ActivityOrigin.phone);
      expect(
        activityOrigin(id: 'w1733000000', localPhoneCopy: true),
        ActivityOrigin.phone,
      );
    });
  });

  group('origin copy', () {
    test('summary words only name manual and phone', () {
      expect(ActivityOrigin.manual.summaryWord, 'Manual');
      expect(ActivityOrigin.phone.summaryWord, 'Phone');
      expect(ActivityOrigin.strap.summaryWord, isNull);
      expect(ActivityOrigin.auto.summaryWord, isNull);
      expect(ActivityOrigin.generic.summaryWord, isNull);
    });

    test('only the strap carries strap copy', () {
      expect(ActivityOrigin.strap.noHrBanner, 'Strap off or out of range');

      for (final origin in [
        ActivityOrigin.manual,
        ActivityOrigin.phone,
        ActivityOrigin.auto,
        ActivityOrigin.generic,
      ]) {
        expect(origin.isStrap, isFalse);
        expect(origin.noHrBanner, 'No readings for this workout');
      }
    });
  });
}
