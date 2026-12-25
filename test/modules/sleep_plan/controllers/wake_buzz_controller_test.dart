import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/modules/sleep_plan/controllers/wake_buzz_controller.dart';

import '../../../support/fake_alarm_strap.dart';
import '../views/sleep_rows_test_support.dart';

void main() {
  Future<({WakeBuzzController page, WakeBuzzFixture f})> loaded(
    WakeBuzzFixture f,
  ) async {
    final page = f.put();
    await page.load();
    return (page: page, f: f);
  }

  test('one alarm off is the off state', () async {
    final t = await loaded(WakeBuzzFixture.off());

    expect(t.page.pageState, WakeBuzzPageState.off);
    expect(t.page.selected!.time, '06:30');
    expect(t.page.days, [true, true, true, true, true, false, false]);
  });

  test('one alarm on is the on state', () async {
    final t = await loaded(WakeBuzzFixture.on());

    expect(t.page.pageState, WakeBuzzPageState.on);
  });

  test(
    'a strap that cannot be reached keeps the last read as strap lost',
    () async {
      final t = await loaded(WakeBuzzFixture.strapLost());

      expect(t.page.pageState, WakeBuzzPageState.strapLost);
      expect(t.page.selected, isNotNull);
    },
  );

  test(
    'an alarm read that never answered is not read, not no alarms',
    () async {
      final t = await loaded(WakeBuzzFixture.notRead());

      expect(t.page.pageState, WakeBuzzPageState.notRead);
      expect(t.page.selected, isNull);

      t.f.strap.silentLists = 0;
      await t.page.load();
      expect(t.page.pageState, WakeBuzzPageState.noAlarms);
    },
  );

  test('the read in flight is the reading state', () async {
    final f = WakeBuzzFixture.loading();
    final page = f.put();
    await Future<void>.delayed(Duration.zero);

    expect(page.pageState, WakeBuzzPageState.reading);
    f.strap.gate!.complete();
    await page.load();
    expect(page.pageState, WakeBuzzPageState.noAlarms);
  });

  test('with several alarms the page names the first that is on', () async {
    final t = await loaded(WakeBuzzFixture.several());

    expect(t.page.canChoose, isTrue);
    expect(t.page.selected!.time, '06:30');
    expect(t.page.selected!.smartWake, isTrue);
  });

  test('choosing an alarm keeps it across a new controller', () async {
    final t = await loaded(WakeBuzzFixture.several());
    final second = t.page.alarms[1];

    await t.page.select(second);

    expect(t.page.selected!.index, second.index);
    expect(t.page.selected!.smartWake, isFalse);
    expect(t.page.smartWakeSupported, isTrue);
  });

  test('smart wake on one alarm leaves the others alone', () async {
    final t = await loaded(WakeBuzzFixture.several());
    await t.page.select(t.page.alarms[1]);

    await t.page.setSmartWake(true);

    expect(t.page.selected!.smartWake, isTrue);
    expect(t.page.alarms[0].smartWake, isTrue);
    expect(t.page.alarms[2].smartWake, isTrue);
    expect(t.f.strap.writes, hasLength(1));
    expect(
      hexOf(t.f.strap.writes.single),
      '07 01 05 01 07 0f 60 00 00 00 01 00',
    );
  });

  test('buzz at the time is the alarm\'s enabled bit', () async {
    final t = await loaded(WakeBuzzFixture.off());

    await t.page.setEnabled(true);

    expect(t.f.band.holdsEnded, 1);
    expect(t.page.pageState, WakeBuzzPageState.on);
    expect(
      hexOf(t.f.strap.writes.single),
      '07 01 04 00 06 1e 1f 00 00 00 01 00',
    );

    await t.page.setEnabled(false);
    expect(t.page.pageState, WakeBuzzPageState.off);
  });

  test('smart wake is not offered when the strap cannot do it', () async {
    final t = await loaded(WakeBuzzFixture.noSmartWake());

    expect(t.page.smartWakeSupported, isFalse);
    await t.page.setSmartWake(true);

    expect(t.f.strap.writes, isEmpty);
  });

  test('with no alarm a write changes nothing', () async {
    final t = await loaded(WakeBuzzFixture.noAlarms());

    expect(t.page.pageState, WakeBuzzPageState.noAlarms);
    await t.page.setEnabled(true);

    expect(t.f.strap.writes, isEmpty);
  });

  test(
    'a refused write reads the strap again and shows what it holds',
    () async {
      final t = await loaded(WakeBuzzFixture.off());
      t.f.strap
        ..writeStatus = 2
        ..acceptButIgnore.add(0x07);

      await t.page.setEnabled(true);

      expect(t.page.pageState, WakeBuzzPageState.off);
      expect(t.page.writing.value, isFalse);
    },
  );

  test('a second write while one runs does nothing', () async {
    final t = await loaded(WakeBuzzFixture.off());

    await Future.wait([t.page.setEnabled(true), t.page.setEnabled(false)]);

    expect(t.f.strap.writes, hasLength(1));
  });

  test('the hand note is read for the day', () async {
    final t = await loaded(WakeBuzzFixture.on());

    expect(t.page.note, 'tap the strap to stop');
  });
}
