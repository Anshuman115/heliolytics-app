import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/all_metrics_day.dart';
import 'package:heliolytics/data/models/breathing_day.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/regularity_day.dart';
import 'package:heliolytics/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_copy.dart';

import '../../../support/display_prefs.dart';
import '../all_metrics_test_support.dart';

void main() {
  test('starts in loading', () {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();

    expect(controller.pageState, AllMetricsPageState.loading);
  });

  test('a loaded day is the grouped list', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();

    await controller.load();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, AllMetricsPageState.groupedList);
    expect(controller.visibleGroups, hasLength(5));
    expect(controller.visibleGroups.first.group, AllMetricGroup.recovery);
  });

  test('typing a group name keeps the whole group and matching rows', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    controller.setQuery('heart');

    expect(controller.pageState, AllMetricsPageState.searchTyping);
    final groups = controller.visibleGroups;
    expect(groups.map((group) => group.group), [
      AllMetricGroup.heart,
      AllMetricGroup.activity,
    ]);
    final heart = groups.first;
    expect(heart.groupMatch, isTrue);
    expect(heart.rows, [
      AllMetricId.heartRate,
      AllMetricId.restingHr,
      AllMetricId.hrv,
    ]);
    final activity = groups.last;
    expect(activity.groupMatch, isFalse);
    expect(activity.rows, [AllMetricId.heartPoints]);
  });

  test('resting heart rate, HRV and stress draw as whole numbers', () async {
    final fixture = AllMetricsFixture()
      ..day = const AllMetricsDay(
        dayKey: allMetricsDayKey,
        day: DayMetric(
          dayKey: allMetricsDayKey,
          restingHr: 54.4,
          hrvRmssd: 51.6,
          stressAvg: 32.3,
        ),
        regularity: RegularityDay(dayKey: allMetricsDayKey),
        breathing: BreathingDay(dayKey: allMetricsDayKey),
      );
    final controller = fixture.put();
    await controller.load();

    expect(controller.valueFor(AllMetricId.restingHr), '54');
    expect(controller.valueFor(AllMetricId.hrv), '52');
    expect(controller.valueFor(AllMetricId.stress), '32');
  });

  test('typing nothing on the list is no results', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    controller.setQuery('sugar');

    expect(controller.visibleGroups, isEmpty);
    expect(controller.pageState, AllMetricsPageState.noResults);
  });

  test('every group closed is the collapsed state', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    controller.toggleAllGroups();

    expect(controller.allCollapsed, isTrue);
    expect(controller.pageState, AllMetricsPageState.groupsCollapsed);
  });

  test('one group closed keeps the grouped list', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    controller.toggleGroup(AllMetricGroup.sleep);

    expect(controller.isCollapsed(AllMetricGroup.sleep), isTrue);
    expect(controller.pageState, AllMetricsPageState.groupedList);
  });

  test('a failed read is the failed state', () async {
    final fixture = AllMetricsFixture()..failing = true;
    final controller = fixture.put();

    await controller.load();

    expect(controller.status.value, LoadStatus.failed);
    expect(controller.pageState, AllMetricsPageState.failedToLoad);
  });

  test('offline with a saved day shows the saved banner', () async {
    final fixture = AllMetricsFixture()
      ..offline = true
      ..savedAt = DateTime.utc(2026, 11, 30, 2);
    final controller = fixture.put();

    await controller.load();

    expect(controller.pageState, AllMetricsPageState.offlineSaved);
    expect(controller.isOffline, isTrue);
  });

  test('an imperial choice draws the distance row in miles', () async {
    addTearDown(Get.reset);
    await chooseDisplayPrefs(units: 'imperial');
    final controller = AllMetricsFixture().put();
    await controller.load();

    expect(controller.valueFor(AllMetricId.distance), '5.2');
    expect(AllMetricsCopy.unit(AllMetricId.distance), 'mi');
  });

  test('routes the server does not serve hide their rows', () async {
    final fixture = AllMetricsFixture()
      ..day = const AllMetricsDay(
        dayKey: allMetricsDayKey,
        day: DayMetric(
          dayKey: allMetricsDayKey,
          steps: 11240,
          sleepScore: 86,
          dayCaloriesKcal: 2480,
          trainingLoad: 12.4,
          readiness: 78,
        ),
        regularity: RegularityDay(dayKey: allMetricsDayKey, index: 82),
        breathing: BreathingDay(dayKey: allMetricsDayKey, perHour: 3),
      );
    final controller = fixture.put();
    await controller.load();

    final groups = {
      for (final view in controller.visibleGroups) view.group: view.rows,
    };
    expect(groups[AllMetricGroup.recovery], [AllMetricId.recovery]);
    expect(groups[AllMetricGroup.activity], [
      AllMetricId.steps,
      AllMetricId.calories,
      AllMetricId.load,
    ]);
    expect(controller.isServed(AllMetricId.energy), isFalse);
    expect(controller.isServed(AllMetricId.recoveryTime), isFalse);
    expect(controller.isServed(AllMetricId.vo2Max), isFalse);
    expect(controller.isServed(AllMetricId.heartPoints), isFalse);
    expect(controller.isServed(AllMetricId.activeMinutes), isFalse);
    expect(controller.isServed(AllMetricId.distance), isFalse);
    expect(controller.isServed(AllMetricId.floors), isFalse);
    expect(controller.isServed(AllMetricId.onYourFeet), isFalse);
    expect(controller.valueFor(AllMetricId.energy), isNull);
    expect(controller.bandFor(AllMetricId.vo2Max), isNull);
    expect(controller.valueFor(AllMetricId.steps), '11,240');

    controller.setQuery('energy');
    expect(controller.visibleGroups, isEmpty);
    expect(controller.pageState, AllMetricsPageState.noResults);
  });

  test('served rows show their values in visibleGroups', () async {
    final controller = AllMetricsFixture().put();
    await controller.load();

    final rows = [for (final view in controller.visibleGroups) ...view.rows];
    expect(
      rows,
      containsAll([
        AllMetricId.energy,
        AllMetricId.recoveryTime,
        AllMetricId.vo2Max,
        AllMetricId.heartPoints,
        AllMetricId.activeMinutes,
        AllMetricId.distance,
        AllMetricId.floors,
        AllMetricId.onYourFeet,
      ]),
    );
    expect(controller.valueFor(AllMetricId.energy), '64');
    expect(controller.valueFor(AllMetricId.recoveryTime), '9');
    expect(controller.valueFor(AllMetricId.vo2Max), '46');
    expect(controller.valueFor(AllMetricId.heartPoints), '38');
    expect(controller.valueFor(AllMetricId.activeMinutes), '46');
    expect(controller.valueFor(AllMetricId.distance), '8.4');
    expect(controller.valueFor(AllMetricId.floors), '12');
    expect(controller.valueFor(AllMetricId.onYourFeet), '9 h 40');
  });

  test('searching for floor finds the Floors row', () async {
    final controller = AllMetricsFixture().put();
    await controller.load();

    controller.setQuery('floor');

    expect(controller.visibleGroups, hasLength(1));
    expect(controller.visibleGroups.single.rows, [AllMetricId.floors]);
  });

  test('the row values and bands match the OpenPencil frame', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    expect(controller.valueFor(AllMetricId.recovery), '78');
    expect(controller.valueFor(AllMetricId.energy), '64');
    expect(controller.valueFor(AllMetricId.recoveryTime), '9');
    expect(controller.valueFor(AllMetricId.vo2Max), '46');
    expect(controller.valueFor(AllMetricId.disturbances), '3');
    expect(controller.valueFor(AllMetricId.steps), '11,240');
    expect(controller.valueFor(AllMetricId.calories), '2,480');
    expect(controller.valueFor(AllMetricId.load), '12.4');
    expect(controller.valueFor(AllMetricId.activeMinutes), '46');
    expect(controller.valueFor(AllMetricId.distance), '8.4');
    expect(controller.valueFor(AllMetricId.floors), '12');
    expect(controller.valueFor(AllMetricId.onYourFeet), '9 h 40');
    expect(controller.valueFor(AllMetricId.heartRate), '68');
    expect(controller.valueFor(AllMetricId.skinTemp), '+0.1');

    expect(controller.bandFor(AllMetricId.recovery), AllMetricBand.good);
    expect(controller.bandFor(AllMetricId.energy), AllMetricBand.fair);
    expect(controller.bandFor(AllMetricId.recoveryTime), AllMetricBand.fair);
    expect(controller.bandFor(AllMetricId.heartPoints), AllMetricBand.fair);
    expect(controller.bandFor(AllMetricId.load), AllMetricBand.fair);
    expect(controller.bandFor(AllMetricId.steps), AllMetricBand.good);
    expect(controller.bandFor(AllMetricId.floors), AllMetricBand.good);
    expect(controller.bandFor(AllMetricId.onYourFeet), AllMetricBand.good);
  });

  test('a missing day leaves values and bands empty', () async {
    final fixture = AllMetricsFixture()..day = null;
    final controller = fixture.put();
    await controller.load();

    expect(controller.valueFor(AllMetricId.steps), isNull);
    expect(controller.bandFor(AllMetricId.steps), isNull);
  });

  test('the hand note is read and its failure leaves it absent', () async {
    final fixture = AllMetricsFixture()
      ..notes = const DayNotes(
        dayKey: allMetricsDayKey,
        notes: {AllMetricsController.noteSlot: 'nothing by that name'},
      );
    final controller = fixture.put();
    await controller.load();

    expect(controller.note, 'nothing by that name');

    final failing = AllMetricsFixture()..notesFail = true;
    final failed = failing.put();
    await failed.load();

    expect(failed.note, isNull);
    expect(failed.status.value, LoadStatus.ready);
  });

  test('backspace and clear edit the query', () async {
    final fixture = AllMetricsFixture();
    final controller = fixture.put();
    await controller.load();

    controller.setQuery('heart');
    controller.backspace();

    expect(controller.query.value, 'hear');

    controller.clearQuery();

    expect(controller.query.value, isEmpty);
    expect(controller.searchFocused.value, isFalse);
    expect(controller.pageState, AllMetricsPageState.groupedList);
  });

  test(
    'the search focuses from an empty query once the day has loaded',
    () async {
      final fixture = AllMetricsFixture();
      final controller = fixture.put();

      controller.focusSearch();
      expect(controller.searchFocused.value, isFalse);

      await controller.load();
      controller.focusSearch();

      expect(controller.searchFocused.value, isTrue);
      expect(controller.query.value, isEmpty);
      expect(controller.pageState, AllMetricsPageState.groupedList);

      controller.unfocusSearch();

      expect(controller.searchFocused.value, isFalse);
    },
  );

  test(
    'opening one group from the collapsed state leaves the others closed',
    () async {
      final fixture = AllMetricsFixture()..collapsedAll = true;
      final controller = fixture.put();
      await controller.load();

      controller.toggleGroup(AllMetricGroup.body);

      expect(controller.isCollapsed(AllMetricGroup.body), isFalse);
      expect(controller.isCollapsed(AllMetricGroup.recovery), isTrue);
      expect(controller.pageState, AllMetricsPageState.groupedList);
    },
  );
}
