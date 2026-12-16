import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';

import '../../../../support/memory_settings.dart';
import '../strap_hr_alerts_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(hrAlertsSettings);
  });

  late HrAlertsFixture f;

  setUp(() {
    f = HrAlertsFixture();
    f.put();
  });

  test('thresholds on is the thresholds state', () async {
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    expect(f.controller.lowBpm.value, 45);
    expect(f.controller.highBpm.value, 150);
    expect(f.controller.interval.value, HrMeasuringInterval.continuous);
  });

  test('both alerts off is the off state', () async {
    f = HrAlertsFixture(
      settingsValue: hrAlertsSettings.copyWith(lowBpm: 0, highBpm: 0),
    );
    f.put();
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.off);
  });

  test('an alert on at a sparse interval is the too sparse state', () async {
    f = HrAlertsFixture(
      settingsValue: hrAlertsSettings.copyWith(
        measuringInterval: HrMeasuringInterval.every10Min,
      ),
    );
    f.put();
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.intervalTooSparse);
  });

  test('the first read is the reading state', () async {
    final pending = Completer<StrapHrAlerts>();
    f.fetchCompleter = pending;
    final load = f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.reading);
    pending.complete(hrAlertsSettings);
    await load;
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  test(
    'a failed read is the read failed state and retry reads again',
    () async {
      f = HrAlertsFixture(readError: StateError('read'));
      f.put();
      await f.controller.load();
      expect(f.controller.state, StrapHrAlertsPageState.readFailed);
      expect(f.controller.status.value, LoadStatus.failed);

      f.readError = null;
      await f.controller.load();
      expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    },
  );

  test('a not configured read is the read failed state', () async {
    f = HrAlertsFixture(
      readError: const ApiException(
        type: ApiFailureType.notConfigured,
        path: 'strap-hr-alerts',
      ),
    );
    f.put();
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.readFailed);
    expect(f.controller.status.value, LoadStatus.notConfigured);
  });

  test('an older read never replaces a newer one', () async {
    final first = Completer<StrapHrAlerts>();
    final second = Completer<StrapHrAlerts>();
    var call = 0;
    when(() => f.hrAlerts.fetch()).thenAnswer((_) {
      call++;
      return call == 1 ? first.future : second.future;
    });
    final staleLoad = f.controller.load();
    final freshLoad = f.controller.load();
    second.complete(
      hrAlertsSettings.copyWith(
        lowBpm: 50,
        measuringInterval: HrMeasuringInterval.every1Min,
      ),
    );
    await freshLoad;
    first.complete(hrAlertsSettings);
    await staleLoad;
    expect(f.controller.lowBpm.value, 50);
    expect(f.controller.interval.value, HrMeasuringInterval.every1Min);
  });

  test('a disconnected strap with a last read is the offline state', () async {
    f = HrAlertsFixture(bandState: unlinked);
    f.put();
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.strapOffline);
  });

  test('connect asks the strap then reads again', () async {
    f = HrAlertsFixture(bandState: unlinked);
    f.put();
    await f.controller.load();
    await f.controller.connect();
    verify(() => f.sync.connect()).called(1);
    verify(() => f.hrAlerts.fetch()).called(2);
    expect(f.controller.state, StrapHrAlertsPageState.strapOffline);
  });

  test('connect runs once while one is already running', () async {
    final gate = Completer<void>();
    f.saveGate = gate;
    when(() => f.hrAlerts.save(any())).thenAnswer((call) async {
      final draft = call.positionalArguments.first as StrapHrAlerts;
      f.saves.add(draft);
      await gate.future;
      return draft;
    });
    await f.controller.load();
    final first = f.controller.save();
    expect(f.controller.state, StrapHrAlertsPageState.saving);
    expect(await f.controller.save(), isFalse);
    expect(f.saves, hasLength(1));
    gate.complete();
    expect(await first, isTrue);
    expect(f.controller.state, StrapHrAlertsPageState.saved);
  });

  test('save sends the draft and lands on the saved state', () async {
    await f.controller.load();
    f.controller.stepLow(5);
    f.controller.stepHigh(-10);
    f.controller.pickInterval(HrMeasuringInterval.every1Min);
    expect(f.controller.lowBpm.value, 50);
    expect(f.controller.highBpm.value, 140);
    expect(await f.controller.save(), isTrue);
    expect(f.saves, hasLength(1));
    expect(f.saves.single.lowBpm, 50);
    expect(f.saves.single.highBpm, 140);
    expect(f.saves.single.measuringInterval, HrMeasuringInterval.every1Min);
    expect(f.controller.state, StrapHrAlertsPageState.saved);
    f.controller.dismissSaved();
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  test('a failed save keeps the draft and retry sends it again', () async {
    await f.controller.load();
    f.controller.stepLow(5);
    f.saveError = StateError('save');
    expect(await f.controller.save(), isFalse);
    expect(f.controller.state, StrapHrAlertsPageState.saveFailed);
    expect(f.controller.lowBpm.value, 50);
    expect(f.saves.single.lowBpm, 50);

    f.saveError = null;
    expect(await f.controller.retrySave(), isTrue);
    expect(f.saves, hasLength(2));
    expect(f.saves.last.lowBpm, 50);
    expect(f.controller.state, StrapHrAlertsPageState.saved);
  });

  test('turning an alert back on clears a failed save', () async {
    await f.controller.load();
    f.controller.setLowEnabled(false);
    f.saveError = StateError('save');
    expect(await f.controller.save(), isFalse);
    expect(f.controller.state, StrapHrAlertsPageState.saveFailed);
    f.controller.setLowEnabled(true);
    expect(f.controller.saveFailed.value, isFalse);
    expect(await f.controller.retrySave(), isFalse);
  });

  test('the interval sheet is the measuring interval state', () async {
    await f.controller.load();
    f.controller.openInterval();
    expect(f.controller.state, StrapHrAlertsPageState.measuringInterval);
    f.controller.closeInterval();
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
  });

  test('steps stay inside the band', () async {
    await f.controller.load();
    for (var i = 0; i < 250; i++) {
      f.controller.stepHigh(1);
    }
    expect(f.controller.highBpm.value, 200);
    for (var i = 0; i < 250; i++) {
      f.controller.stepLow(-1);
    }
    expect(f.controller.lowBpm.value, 40);
  });

  test('switching an alert on fills the band edge, off clears it', () async {
    f = HrAlertsFixture(
      settingsValue: hrAlertsSettings.copyWith(lowBpm: 0, highBpm: 0),
    );
    f.put();
    await f.controller.load();
    expect(f.controller.state, StrapHrAlertsPageState.off);
    f.controller.setLowEnabled(true);
    expect(f.controller.lowBpm.value, 40);
    expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    f.controller.setHighEnabled(true);
    expect(f.controller.highBpm.value, 200);
    f.controller.setLowEnabled(false);
    f.controller.setHighEnabled(false);
    expect(f.controller.state, StrapHrAlertsPageState.off);
  });

  test('interval alertsOn only at continuous and 1 min', () {
    expect(HrMeasuringInterval.continuous.alertsOn, isTrue);
    expect(HrMeasuringInterval.every1Min.alertsOn, isTrue);
    expect(HrMeasuringInterval.every5Min.alertsOn, isFalse);
    expect(HrMeasuringInterval.every10Min.alertsOn, isFalse);
    expect(HrMeasuringInterval.every30Min.alertsOn, isFalse);
  });

  group('irregular rhythm row', () {
    test('load shows the stored value and clears an old failure', () async {
      await testSettings.set(AfMonitoringService.storageKey, true);
      f = HrAlertsFixture();
      f.controller.afFailed.value = true;

      await f.controller.load();

      expect(f.controller.afRowState, AfRowState.on);
      expect(f.controller.afFailed.value, isFalse);
    });

    test('a tap writes the opposite once and stores it', () async {
      await f.controller.toggleAf();

      expect(f.afWrites, [true]);
      expect(f.controller.afRowState, AfRowState.on);
      expect(f.afStore.getBool(AfMonitoringService.storageKey), isTrue);
    });

    test('a second tap while sending sends nothing', () async {
      f.afGate = Completer<void>();
      final first = f.controller.toggleAf();
      await Future<void>.delayed(Duration.zero);
      expect(f.controller.afRowState, AfRowState.sending);

      await f.controller.toggleAf();
      f.afGate!.complete();
      await first;

      expect(f.afWrites, [true]);
      expect(f.controller.afRowState, AfRowState.on);
    });

    test('a refused write keeps the stored value and marks failed', () async {
      f.afAccepts = false;

      await f.controller.toggleAf();

      expect(f.controller.afRowState, AfRowState.failed);
      expect(f.controller.afOn, isFalse);
      expect(f.afStore.getBool(AfMonitoringService.storageKey), isNull);
    });

    test('an unavailable strap marks failed', () async {
      f.afUnavailable = true;

      await f.controller.toggleAf();

      expect(f.controller.afRowState, AfRowState.failed);
      expect(f.controller.afOn, isFalse);
    });

    test('the next toggle clears the failure', () async {
      f.afAccepts = false;
      await f.controller.toggleAf();
      f.afAccepts = true;

      await f.controller.toggleAf();

      expect(f.controller.afFailed.value, isFalse);
      expect(f.controller.afRowState, AfRowState.on);
    });

    test('the row does not change the page state', () async {
      await f.controller.load();
      f.afAccepts = false;

      await f.controller.toggleAf();

      expect(f.controller.state, StrapHrAlertsPageState.thresholds);
    });
  });
}
