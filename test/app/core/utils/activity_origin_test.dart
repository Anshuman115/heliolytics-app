import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/utils/activity_origin.dart';
import 'package:heliolytics/app/core/utils/activity_origin_copy.dart';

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
    test('activity words', () {
      expect(ActivityOrigin.manual.activityWord, 'Manual');
      expect(ActivityOrigin.phone.activityWord, 'Phone');
      expect(ActivityOrigin.strap.activityWord, 'Workout');
      expect(ActivityOrigin.auto.activityWord, 'Auto session');
      expect(ActivityOrigin.generic.activityWord, 'Workout');
    });

    test('summary words only name manual and phone', () {
      expect(ActivityOrigin.manual.summaryWord, 'Manual');
      expect(ActivityOrigin.phone.summaryWord, 'Phone');
      expect(ActivityOrigin.strap.summaryWord, isNull);
      expect(ActivityOrigin.auto.summaryWord, isNull);
      expect(ActivityOrigin.generic.summaryWord, isNull);
    });

    test('only the strap carries strap copy', () {
      expect(ActivityOrigin.strap.noHrBody, 'The strap skipped this one.');
      expect(
        ActivityOrigin.strap.noDetailBody,
        'The strap logged a session, not a trace.',
      );
      expect(ActivityOrigin.strap.noHrBanner, 'Strap off or out of range');

      for (final origin in [
        ActivityOrigin.manual,
        ActivityOrigin.phone,
        ActivityOrigin.auto,
        ActivityOrigin.generic,
      ]) {
        expect(origin.isStrap, isFalse);
        expect(origin.noHrBody, 'No readings for this workout.');
        expect(origin.noHrBanner, 'No readings for this workout');
      }
    });

    test('a manual entry says it has no trace', () {
      expect(
        ActivityOrigin.manual.noDetailBody,
        'No trace for a manual entry.',
      );
      expect(
        ActivityOrigin.generic.noDetailBody,
        'Only the session summary was saved.',
      );
    });
  });
}
