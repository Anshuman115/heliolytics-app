import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_alarm.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_protocol.dart';

import '../../../../../support/fake_alarm_strap.dart';

void main() {
  group('capabilities', () {
    test('version 3 offers smart wake only when the strap says so', () {
      expect(
        decodeAlarmCapabilities(hexBytes('02 03 0a 00 00 01')).smartWake,
        isTrue,
      );
      expect(
        decodeAlarmCapabilities(hexBytes('02 03 0a 00 00 00')).smartWake,
        isFalse,
      );
      expect(
        decodeAlarmCapabilities(hexBytes('02 03 0a 00')).smartWake,
        isFalse,
      );
    });

    test('before version 3 smart wake is assumed', () {
      expect(
        decodeAlarmCapabilities(hexBytes('02 02 05 00 01')).smartWake,
        isTrue,
      );
      expect(
        decodeAlarmCapabilities(hexBytes('02 01 05 00')).smartWake,
        isTrue,
      );
    });

    test('workday needs version 2 and the strap saying so', () {
      expect(
        decodeAlarmCapabilities(hexBytes('02 02 05 00 01')).workday,
        isTrue,
      );
      expect(
        decodeAlarmCapabilities(hexBytes('02 02 05 00 00')).workday,
        isFalse,
      );
      expect(
        decodeAlarmCapabilities(hexBytes('02 01 05 00 01')).workday,
        isFalse,
      );
      expect(decodeAlarmCapabilities(hexBytes('02 02 05 00')).workday, isFalse);
    });

    test('maxCount and the title status come from the strap', () {
      final caps = decodeAlarmCapabilities(hexBytes('02 03 0c 01 00 01'));

      expect(caps.maxCount, 12);
      expect(caps.titles, isTrue);
    });

    test('a short or wrong reply is rejected', () {
      expect(
        () => decodeAlarmCapabilities(hexBytes('02 03 0a')),
        throwsA(isA<StrapAlarmProtocolException>()),
      );
      expect(
        () => decodeAlarmCapabilities(hexBytes('0a 03 0a 00')),
        throwsA(isA<StrapAlarmProtocolException>()),
      );
    });
  });

  group('list', () {
    final plain = decodeAlarmCapabilities(hexBytes('02 03 0a 00 00 01'));
    final titled = decodeAlarmCapabilities(hexBytes('02 03 0a 01 00 01'));

    test('a zero count is an empty list', () {
      expect(decodeAlarmList(hexBytes('0a 00'), plain), isEmpty);
    });

    test('a record is read field by field', () {
      final alarm = decodeAlarmList(
        hexBytes('0a 01 05 02 06 0f 7f 00 00 00 01 0a'),
        plain,
      ).single;

      expect(alarm.flags, 0x05);
      expect(alarm.index, 2);
      expect(alarm.time, '06:15');
      expect(alarm.repeatMask, 0x7F);
      expect(alarm.source, 1);
      expect(alarm.smartWakeMinutes, 10);
      expect(alarm.enabled, isTrue);
      expect(alarm.smartWake, isTrue);
    });

    test('the four mask bytes are little endian', () {
      final alarm = decodeAlarmList(
        hexBytes('0a 01 04 00 07 1e 80 00 00 00 01 00'),
        plain,
      ).single;

      expect(alarm.repeatMask, strapAlarmWorkday);
    });

    test('titles end at the zero byte, even when empty', () {
      final alarms = decodeAlarmList(
        hexBytes(
          '0a 02 48 69 00 04 00 07 1e 1f 00 00 00 01 00 '
          '00 04 01 08 00 60 00 00 00 01 00',
        ),
        titled,
      );

      expect(alarms.map((a) => a.title), ['Hi', '']);
      expect(alarms.last.time, '08:00');
    });

    test(
      'a missing terminator, a short record or extra bytes is a failure',
      () {
        for (final bad in [
          '0a 01 48 69',
          '0a 01 04 00 07 1e 1f 00 00 00 01',
          '0a 02 04 00 07 1e 1f 00 00 00 01 00',
          '0a 00 00',
          '0a',
        ]) {
          expect(
            () => decodeAlarmList(
              hexBytes(bad),
              bad.startsWith('0a 01 48') ? titled : plain,
            ),
            throwsA(isA<StrapAlarmProtocolException>()),
            reason: bad,
          );
        }
      },
    );

    test(
      'a time that is not a clock time or a slot listed twice is a failure',
      () {
        expect(
          () => decodeAlarmList(
            hexBytes('0a 01 04 00 18 00 1f 00 00 00 01 00'),
            plain,
          ),
          throwsA(isA<StrapAlarmProtocolException>()),
        );
        expect(
          () => decodeAlarmList(
            hexBytes(
              '0a 02 04 00 07 1e 1f 00 00 00 01 00 04 00 08 1e 1f 00 00 00 01 00',
            ),
            plain,
          ),
          throwsA(isA<StrapAlarmProtocolException>()),
        );
      },
    );
  });

  group('masks and flags', () {
    test('the day bits are Monday 01 to Sunday 40', () {
      expect(StrapAlarm.daysToMask('1111100'), 0x1F);
      expect(StrapAlarm.daysToMask('0000011'), 0x60);
      expect(StrapAlarm.daysToMask('1111111'), 0x7F);
      expect(StrapAlarm.daysToMask('0000000'), 0);
      expect(StrapAlarm.daysToMask('0000001'), 0x40);
      expect(StrapAlarm.maskToDays(0x1F), '1111100');
    });

    test('the workday calendar reads as the working week', () {
      const alarm = StrapAlarm(
        index: 0,
        hour: 7,
        minute: 0,
        repeatMask: strapAlarmWorkday,
        flags: 4,
      );

      expect(alarm.daysMask, '1111100');
    });

    test('an edit keeps every flag bit but smart and enabled', () {
      expect(
        StrapAlarm.editedFlags(0xFF, smartWake: false, enabled: false),
        0xFA,
      );
      expect(
        StrapAlarm.editedFlags(0x02, smartWake: true, enabled: true),
        0x07,
      );
      expect(
        StrapAlarm.editedFlags(0x00, smartWake: false, enabled: true),
        0x04,
      );
    });

    test('an acknowledgement is two bytes with the right opcode', () {
      expect(decodeAlarmAck(hexBytes('04 01'), strapAlarmAddReply), 1);
      expect(decodeAlarmAck(hexBytes('04 05'), strapAlarmAddReply), 5);
      expect(
        () => decodeAlarmAck(hexBytes('06 01'), strapAlarmAddReply),
        throwsA(isA<StrapAlarmProtocolException>()),
      );
      expect(
        () => decodeAlarmAck(hexBytes('04'), strapAlarmAddReply),
        throwsA(isA<StrapAlarmProtocolException>()),
      );
    });
  });
}
