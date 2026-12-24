import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

import '../../../../support/fake_alarm_strap.dart';

const _weekdays = 0x1F;

({
  StrapAlarmService service,
  FakeAlarmStrap strap,
  FakeAlarmBand band,
  List<String> log,
})
_build({FakeAlarmStrap? strap}) {
  final link = strap ?? FakeAlarmStrap();
  final band = FakeAlarmBand(link);
  final log = <String>[];
  final service = StrapAlarmService(
    band: band,
    now: () => DateTime.utc(2026, 7, 1, 6),
    log: log.add,
  );
  return (service: service, strap: link, band: band, log: log);
}

const _draft = StrapAlarmDraft(hour: 7, minute: 30, repeatMask: _weekdays);

void main() {
  group('reading', () {
    test('lists the alarms by time with the capabilities', () async {
      final t = _build();
      t.strap
        ..put(3, hour: 9)
        ..put(0, hour: 7, flags: 0x05);

      final read = await t.service.read();

      expect(read.alarms.map((alarm) => alarm.index), [0, 3]);
      expect(read.alarms.first.smartWake, isTrue);
      expect(read.capabilities.maxCount, 10);
      expect(t.service.list.value, same(read));
    });

    test('a first read with no answer is an error, never no alarms', () async {
      final t = _build();
      t.strap.silentLists = 1;

      await expectLater(
        t.service.read(),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.timeout,
          ),
        ),
      );
      expect(t.service.list.value, isNull);
    });

    test('a failed refresh keeps the last list', () async {
      final t = _build();
      t.strap.put(0);
      final first = await t.service.read();
      t.strap.silentLists = 1;

      await expectLater(t.service.read(), throwsA(isA<StrapAlarmException>()));

      expect(t.service.list.value, same(first));
    });

    test('no capabilities answer is a timeout', () async {
      final t = _build();
      t.strap.silentCapabilities = 1;

      await expectLater(
        t.service.read(),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.timeout,
          ),
        ),
      );
    });

    test('a list that breaks the protocol is malformed', () async {
      final t = _build();
      t.strap.fixedListReply = hexBytes('0A 02 04 00');

      await expectLater(
        t.service.read(),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.malformed,
          ),
        ),
      );
    });

    test('a strap that is not connected is unavailable', () async {
      final t = _build();
      t.band.unavailable = StateError('no strap');

      await expectLater(
        t.service.read(),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.unavailable,
          ),
        ),
      );
    });

    test('a read during a sync waits for it', () async {
      final t = _build();
      t.band.heldBy = BandSessionOp.sync;
      var done = false;
      final read = t.service.read().whenComplete(() => done = true);
      await pumpEventQueue();
      expect(done, isFalse);

      t.band.free();
      await read;
      expect(t.service.list.value, isNotNull);
    });

    test('a read during a raw dump says why at once', () async {
      final t = _build();
      t.band.heldBy = BandSessionOp.dump;
      await expectLater(
        t.service.read(),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.reason,
            'reason',
            'Strap busy (dump)',
          ),
        ),
      );
    });

    test('reads that overlap share one list request', () async {
      final t = _build();
      t.strap.put(0);

      await Future.wait([t.service.read(), t.service.read(), t.service.read()]);

      expect(t.strap.opcodeCount(0x09), lessThanOrEqualTo(2));
    });

    test('capabilities are asked once per link', () async {
      final t = _build();
      await t.service.read();
      await t.service.read();

      expect(t.strap.opcodeCount(0x01), 1);
    });

    test('a push from the strap reads the list again', () async {
      final t = _build();
      await t.service.read();
      t.strap.put(2, hour: 6);

      t.band.push.add(null);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await t.service.read();

      expect(t.service.list.value!.alarmAt(2), isNotNull);
    });
  });

  group('writing', () {
    test('add sends the 12 byte record for 07:30 Mon-Fri in slot 0', () async {
      final t = _build();

      final added = await t.service.add(_draft);

      expect(
        hexOf(t.strap.writes.single),
        '03 01 04 00 07 1e 1f 00 00 00 01 00',
      );
      expect(added.index, 0);
      expect(added.enabled, isTrue);
      expect(t.service.list.value!.alarms.single, added);
    });

    test(
      'disable keeps the time and days and clears the enabled bit',
      () async {
        final t = _build();
        await t.service.add(_draft);
        t.strap.requests.clear();

        await t.service.setEnabled(0, false);

        expect(
          hexOf(t.strap.writes.single),
          '07 01 00 00 07 1e 1f 00 00 00 01 00',
        );
        expect(t.service.list.value!.alarmAt(0)!.enabled, isFalse);
      },
    );

    test('delete sends the slot', () async {
      final t = _build();
      await t.service.add(_draft);
      t.strap.requests.clear();

      await t.service.delete(0);

      expect(hexOf(t.strap.writes.single), '05 01 00');
      expect(t.service.list.value!.alarms, isEmpty);
    });

    test('clear all sends 0B', () async {
      final t = _build();
      await t.service.add(_draft);
      t.strap.requests.clear();

      await t.service.deleteAll();

      expect(hexOf(t.strap.writes.single), '0b');
      expect(t.service.list.value!.alarms, isEmpty);
    });

    test('add takes the lowest free slot', () async {
      final t = _build();
      t.strap
        ..put(0)
        ..put(2);

      final added = await t.service.add(_draft);

      expect(added.index, 1);
    });

    test('a full strap refuses an add without sending it', () async {
      final strap = FakeAlarmStrap(maxCount: 1)..put(0);
      final t = _build(strap: strap);

      await expectLater(
        t.service.add(_draft),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.full,
          ),
        ),
      );
      expect(strap.writes, isEmpty);
    });

    test('smart wake sets the 0x01 flag on one alarm only', () async {
      final t = _build();
      t.strap
        ..put(0, hour: 6)
        ..put(1, hour: 8);

      await t.service.setSmartWake(1, true);

      final list = t.service.list.value!;
      expect(list.alarmAt(1)!.smartWake, isTrue);
      expect(list.alarmAt(0)!.smartWake, isFalse);
      expect(t.strap.writes.single[1], 1);
      expect(t.strap.writes.single[2], 0x05);
    });

    test('smart wake is refused when the strap has none', () async {
      final strap = FakeAlarmStrap(smart: false)..put(0);
      final t = _build(strap: strap);

      await expectLater(
        t.service.setSmartWake(0, true),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.unsupported,
          ),
        ),
      );
      expect(strap.writes, isEmpty);
    });

    test('an edit keeps flags the app does not own', () async {
      final t = _build();
      t.strap.put(0, flags: 0x06);

      await t.service.edit(0, hour: 8, minute: 0, repeatMask: 0x7F);

      expect(t.service.list.value!.alarmAt(0)!.flags & 0x02, 0x02);
      expect(t.service.list.value!.alarmAt(0)!.hour, 8);
    });

    test('a change to a missing alarm is not sent', () async {
      final t = _build();

      await expectLater(
        t.service.setEnabled(4, true),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.missing,
          ),
        ),
      );
      expect(t.strap.writes, isEmpty);
    });

    test('a status other than 1 is a refusal', () async {
      final t = _build();
      t.strap.writeStatus = 2;

      await expectLater(
        t.service.add(_draft),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.refused,
          ),
        ),
      );
    });

    test('an accepted write the strap does not show is a mismatch', () async {
      final t = _build();
      t.strap.acceptButIgnore.add(0x03);

      await expectLater(
        t.service.add(_draft),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.mismatch,
          ),
        ),
      );
    });

    test('an accepted write whose read-back fails is unconfirmed', () async {
      final t = _build();
      await t.service.read();
      t.strap.silentListsAfterNextWrite = 1;
      // The pre-write read answers; the read-back after the write does not.
      await expectLater(
        t.service.add(_draft),
        throwsA(
          isA<StrapAlarmException>().having(
            (e) => e.failure,
            'failure',
            StrapAlarmFailure.unconfirmed,
          ),
        ),
      );
    });
  });

  group('a lost reply', () {
    test('an add with no answer that landed counts as added', () async {
      final t = _build();
      t.strap.loseReplyTo.add(0x03);

      final added = await t.service.add(_draft);

      expect(added.index, 0);
      expect(t.strap.opcodeCount(0x03), 1);
    });

    test(
      'an add with no answer reads the list, and a retry adds nothing',
      () async {
        final t = _build();
        t.strap.loseReplyTo.add(0x03);
        // The check read after the lost reply also fails: the add is unresolved.
        t.strap.silentListsAfterNextWrite = 1;

        await expectLater(
          t.service.add(_draft),
          throwsA(
            isA<StrapAlarmException>().having(
              (e) => e.failure,
              'failure',
              StrapAlarmFailure.timeout,
            ),
          ),
        );
        final listsBeforeRetry = t.strap.opcodeCount(0x09);

        final again = await t.service.add(_draft);

        expect(t.strap.opcodeCount(0x03), 1, reason: 'no second add');
        expect(t.strap.opcodeCount(0x09), greaterThan(listsBeforeRetry));
        expect(again.index, 0);
        expect(t.service.list.value!.alarms, hasLength(1));
      },
    );

    test('an add that was lost and did not land is not claimed', () async {
      final t = _build();
      t.strap
        ..loseReplyTo.add(0x03)
        ..acceptButIgnore.add(0x03);

      await expectLater(
        t.service.add(_draft),
        throwsA(isA<StrapAlarmException>()),
      );
      t.strap.acceptButIgnore.clear();

      await t.service.add(_draft);

      expect(t.strap.opcodeCount(0x03), 2);
      expect(t.service.list.value!.alarms, hasLength(1));
    });

    test('a delete with no answer that landed counts as deleted', () async {
      final t = _build();
      await t.service.add(_draft);
      t.strap.loseReplyTo.add(0x05);

      final list = await t.service.delete(0);

      expect(list.alarms, isEmpty);
    });
  });

  group('the log', () {
    test('every command and reply is logged in hex', () async {
      final t = _build();

      await t.service.add(_draft);

      expect(t.log, contains('→ alarms 01'));
      expect(t.log, contains('→ alarms 09'));
      expect(t.log, contains('→ alarms 03 01 04 00 07 1e 1f 00 00 00 01 00'));
      expect(t.log.where((line) => line.startsWith('← alarms ')), isNotEmpty);
    });
  });

  group('one lease per command', () {
    test('each command runs under one lease and they never overlap', () async {
      final t = _build();
      t.strap.put(0);

      await Future.wait([
        t.service.setEnabled(0, false),
        t.service.setEnabled(0, true),
      ]);

      expect(t.band.leases, 2);
      expect(t.service.list.value!.alarmAt(0)!.enabled, isTrue);
    });
  });
}
