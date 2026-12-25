import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../strap_hr_alerts_test_support.dart';

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 5));

/// Puts the fixture's controller and waits for its first read.
Future<HrAlertsFixture> _loaded(HrAlertsFixture fixture) async {
  fixture.put();
  for (var i = 0; i < 200; i++) {
    if (fixture.controller.status.value != LoadStatus.loading) break;
    await _settle();
  }
  return fixture;
}

void main() {
  tearDown(resetGetx);

  test('thresholds on is the thresholds state', () async {
    final f = await _loaded(HrAlertsFixture());

    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    expect(f.controller.low, 45);
    expect(f.controller.high, 150);
    expect(f.controller.measuring, 0xfe);
    expect(f.controller.band, (40, 200));
  });

  test('both alerts off is the off state', () async {
    final f = await _loaded(
      HrAlertsFixture(values: {interval: 0xfe, highKey: 0, lowKey: 0}),
    );

    expect(f.controller.state, StrapHrAlertsPageState.off);
  });

  test('an alert on at a sparse interval is the too sparse state', () async {
    final f = await _loaded(
      HrAlertsFixture(values: {interval: 10, highKey: 150, lowKey: 0}),
    );

    expect(f.controller.state, StrapHrAlertsPageState.intervalTooSparse);
  });

  test('the first read is the reading state', () async {
    final f = HrAlertsFixture()..gate = Completer<void>();
    f.put();
    await _settle();
    expect(f.controller.state, StrapHrAlertsPageState.reading);

    f.gate!.complete();
    for (var i = 0; i < 200; i++) {
      if (f.controller.status.value != LoadStatus.loading) break;
      await _settle();
    }
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  for (final (name, arrange, message) in [
    (
      'no answer',
      (HrAlertsFixture f) => f.silent = true,
      'The strap did not answer.',
    ),
    ('busy', (HrAlertsFixture f) => f.busy = true, 'Strap busy'),
    ('offline', (HrAlertsFixture f) => f.band.drop(), 'away'),
  ]) {
    test('a first read with the strap $name is read failed', () async {
      final f = HrAlertsFixture();
      arrange(f);
      await _loaded(f);

      expect(f.controller.state, StrapHrAlertsPageState.readFailed);
      expect(f.controller.status.value, LoadStatus.failed);
      expect(f.controller.readError.value, message);
    });
  }

  test('retry after a failed read reads again', () async {
    final f = await _loaded(HrAlertsFixture()..silent = true);

    f.silent = false;
    await f.controller.load();

    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  test('a lost link is offline and keeps the last read, not edits', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.stepHigh(-1);

    f.band.drop();
    await _settle();

    expect(f.controller.state, StrapHrAlertsPageState.strapOffline);
    expect(f.controller.high, 150);
  });

  test('connect asks the strap then reads again', () async {
    final f = await _loaded(HrAlertsFixture());
    f.band.drop();

    await f.controller.connect();

    expect(f.connectCalls, 1);
    expect(f.controller.state, StrapHrAlertsPageState.strapOffline);
  });

  test('a push keeps unsaved edits and updates the rest', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.stepHigh(-1);

    f.values[highKey] = 160;
    f.values[lowKey] = 50;
    f.push();

    expect(f.controller.high, 140);
    expect(f.controller.low, 50);
  });

  test('steps move through the strap choices and stop at the ends', () async {
    final f = await _loaded(HrAlertsFixture());

    f.controller.stepHigh(1);
    expect(f.controller.high, 160);
    f.controller.stepHigh(1);
    f.controller.stepHigh(1);
    expect(f.controller.high, 200);
    f.controller.stepLow(-1);
    f.controller.stepLow(-1);
    expect(f.controller.low, 40);
  });

  test('on picks the last high and the first low choice', () async {
    final f = await _loaded(
      HrAlertsFixture(values: {interval: 0xfe, highKey: 0, lowKey: 0}),
    );

    f.controller.setHighEnabled(true);
    f.controller.setLowEnabled(true);

    expect(f.controller.high, 200);
    expect(f.controller.low, 40);
    expect(f.writes, isEmpty);
  });

  test('save writes only the edited keys in one message', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.stepHigh(-1);
    f.controller.stepLow(1);

    expect(await f.controller.save(), isTrue);

    expect(f.writes, ['05 08 01 00 02 02 10 8c 03 10 32']);
    expect(f.controller.state, StrapHrAlertsPageState.saved);
    f.controller.dismissSaved();
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  test('a slow interval saves the alerts as off', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.pickInterval(5);
    expect(f.controller.state, StrapHrAlertsPageState.intervalTooSparse);

    expect(await f.controller.save(), isTrue);

    expect(f.writes, ['05 08 01 00 03 01 10 05 02 10 00 03 10 00']);
    expect(f.controller.high, 0);
    f.controller.dismissSaved();
    expect(f.controller.state, StrapHrAlertsPageState.off);
  });

  test('saving with no change keeps alerts a slow interval paused', () async {
    final f = await _loaded(
      HrAlertsFixture(values: {interval: 5, highKey: 140, lowKey: 45}),
    );
    expect(f.controller.state, StrapHrAlertsPageState.intervalTooSparse);

    await f.controller.save();

    expect(f.writes, isEmpty);
    expect(f.controller.high, 140);
  });

  test('another value held shows the strap value until retried', () async {
    final f = await _loaded(
      HrAlertsFixture(values: {interval: 0xfe, highKey: 140, lowKey: 45}),
    );
    f.ignored.add(highKey);
    f.controller.stepHigh(1);

    expect(await f.controller.save(), isFalse);

    expect(f.writes, ['05 08 01 00 01 02 10 96']);
    expect(f.controller.state, StrapHrAlertsPageState.notConfirmed);
    expect(f.controller.high, 140);
    final result = f.controller.unconfirmed.value!;
    expect((result.requested, result.actual), (150, 140));

    f.ignored.clear();
    expect(await f.controller.retrySave(), isTrue);
    expect(f.writes.last, '05 08 01 00 01 02 10 96');
    expect(f.controller.high, 150);
    expect(f.controller.state, StrapHrAlertsPageState.saved);
  });

  for (final (name, arrange, message) in [
    (
      'refused',
      (HrAlertsFixture f) => f.refuses = true,
      'The strap did not accept the change.',
    ),
    (
      'not answering',
      (HrAlertsFixture f) => f.silent = true,
      'The strap did not answer.',
    ),
    ('busy', (HrAlertsFixture f) => f.busy = true, 'Strap busy'),
    ('offline', (HrAlertsFixture f) => f.band.away = true, 'away'),
    (
      'locked',
      (HrAlertsFixture f) => f.locked.add(highKey),
      'The strap does not allow changing this.',
    ),
  ]) {
    test('a save with the strap $name keeps the draft', () async {
      final f = await _loaded(HrAlertsFixture());
      f.controller.stepHigh(-1);
      arrange(f);

      expect(await f.controller.save(), isFalse);

      expect(f.controller.state, StrapHrAlertsPageState.saveFailed);
      expect(f.controller.saveError.value, message);
      expect(f.controller.highBpm.value, 140);
    });
  }

  test('an edit clears a failed save', () async {
    final f = await _loaded(HrAlertsFixture()..refuses = true);
    f.controller.stepHigh(-1);
    await f.controller.save();

    f.controller.stepHigh(-1);

    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    expect(await f.controller.retrySave(), isFalse);
  });

  test('a second save and edits while one runs are ignored', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.stepHigh(-1);
    f.gate = Completer<void>();

    final first = f.controller.save();
    expect(f.controller.state, StrapHrAlertsPageState.saving);
    expect(await f.controller.save(), isFalse);
    f.controller.stepHigh(-1);
    f.gate!.complete();

    expect(await first, isTrue);
    expect(f.writes, hasLength(1));
    expect(f.controller.high, 140);
  });

  test('the interval sheet is the measuring interval state', () async {
    final f = await _loaded(HrAlertsFixture());
    f.controller.openInterval();
    expect(f.controller.state, StrapHrAlertsPageState.measuringInterval);
    f.controller.closeInterval();
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  group('high stress', () {
    HrAlertsFixture stressed() => HrAlertsFixture(
      values: {interval: 0xfe, highKey: 150, stressBuzzKey: 0},
    );

    test('a tap writes the switch at once and keeps edits', () async {
      final f = await _loaded(stressed());
      f.controller.stepHigh(-1);

      await f.controller.toggleStress();

      expect(f.writes, ['05 08 01 00 01 14 0b 01']);
      expect(f.controller.held.value!.stressBuzz, isTrue);
      expect(f.controller.high, 140);
    });

    test('a second tap while sending sends nothing', () async {
      final f = await _loaded(stressed());
      f.gate = Completer<void>();

      final first = f.controller.toggleStress();
      expect(f.controller.stressSending.value, isTrue);
      await f.controller.toggleStress();
      f.gate!.complete();
      await first;

      expect(f.writes, hasLength(1));
    });

    test('a refused write keeps the value and marks failed', () async {
      final f = await _loaded(stressed()..refuses = true);

      await f.controller.toggleStress();

      expect(f.controller.stressFailed.value, isTrue);
      expect(f.controller.held.value!.stressBuzz, isFalse);
    });

    test('a value not held marks failed', () async {
      final f = await _loaded(stressed()..ignored.add(stressBuzzKey));

      await f.controller.toggleStress();

      expect(f.controller.stressUnconfirmed.value!.actual, 0);
      expect(f.controller.held.value!.stressBuzz, isFalse);
    });
  });

  group('irregular rhythm row', () {
    test('load shows the stored value and clears an old failure', () async {
      await testSettings.set(AfMonitoringService.storageKey, true);
      final f = HrAlertsFixture();
      f.controller.afFailed.value = true;

      await f.controller.load();

      expect(f.controller.afRowState, AfRowState.on);
      expect(f.controller.afFailed.value, isFalse);
    });

    test('a tap writes the opposite once and stores it', () async {
      final f = HrAlertsFixture();

      await f.controller.toggleAf();

      expect(f.afWrites, [true]);
      expect(f.controller.afRowState, AfRowState.on);
      expect(f.afStore.getBool(AfMonitoringService.storageKey), isTrue);
    });

    test('a second tap while sending sends nothing', () async {
      final f = HrAlertsFixture()..afGate = Completer<void>();
      final first = f.controller.toggleAf();
      await _settle();
      expect(f.controller.afRowState, AfRowState.sending);

      await f.controller.toggleAf();
      f.afGate!.complete();
      await first;

      expect(f.afWrites, [true]);
      expect(f.controller.afRowState, AfRowState.on);
    });

    test('a refused write keeps the stored value and marks failed', () async {
      final f = HrAlertsFixture()..afAccepts = false;

      await f.controller.toggleAf();

      expect(f.controller.afRowState, AfRowState.failed);
      expect(f.controller.afOn, isFalse);
      expect(f.afStore.getBool(AfMonitoringService.storageKey), isNull);
    });

    test('an unavailable strap marks failed', () async {
      final f = HrAlertsFixture()..busy = true;

      await f.controller.toggleAf();

      expect(f.controller.afRowState, AfRowState.failed);
      expect(f.controller.afOn, isFalse);
    });

    test('the next toggle clears the failure', () async {
      final f = HrAlertsFixture()..afAccepts = false;
      await f.controller.toggleAf();
      f.afAccepts = true;

      await f.controller.toggleAf();

      expect(f.controller.afFailed.value, isFalse);
      expect(f.controller.afRowState, AfRowState.on);
    });

    test('the row does not change the page state', () async {
      final f = await _loaded(HrAlertsFixture()..afAccepts = false);

      await f.controller.toggleAf();

      expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    });
  });
}
