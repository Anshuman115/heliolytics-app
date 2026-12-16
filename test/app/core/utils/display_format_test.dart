import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';

import '../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  final evening = DateTime.utc(2026, 12, 11, 21, 5);
  final morning = DateTime.utc(2026, 12, 11, 6, 44);
  final midnight = DateTime.utc(2026, 12, 11, 0, 5);

  test('without a registered holder the 24 h clock draws', () {
    expect(formatWallClock(evening), '21:05');
    expect(displayImperial(), isFalse);
    expect(displayWeekStartDay(), DateTime.monday);
  });

  test('24 h draws padded or short hours', () async {
    await chooseDisplayPrefs();

    expect(formatWallClock(morning), '06:44');
    expect(formatWallClock(morning, padHour: false), '6:44');
    expect(formatWallClock(evening), '21:05');
  });

  test('12 h draws lowercase am and pm for every hour', () async {
    await chooseDisplayPrefs(timeFormat: '12h');

    expect(formatWallClock(evening), '9:05 pm');
    expect(formatWallClock(morning), '6:44 am');
    expect(formatWallClock(midnight), '12:05 am');
    expect(formatWallClock(DateTime.utc(2026, 12, 11, 12, 0)), '12:00 pm');
    expect(formatWallClock(morning, padHour: false), '6:44 am');
  });

  test('the chart time follows the choice on the IST wall clock', () async {
    final instant = DateTime.utc(2026, 10, 20, 0, 0);
    await chooseDisplayPrefs();
    expect(formatChartTime(instant), '05:30');

    await chooseDisplayPrefs(timeFormat: '12h');

    expect(formatChartTime(instant), '5:30 am');
  });

  test('the size helpers follow the unit choice', () async {
    await chooseDisplayPrefs();
    expect(displayHeight(178), '178 cm');
    expect(displayWeight(72), '72 kg');
    expect(displayDistance(4200), '4.2 km');
    expect(distanceUnitLabel(), 'km');
    expect(distanceInChosenUnit(8), 8);

    await chooseDisplayPrefs(units: 'imperial');

    expect(displayHeight(178), '5′10″');
    expect(displayWeight(72), '159 lb');
    expect(displayDistance(4200), '2.6 mi');
    expect(distanceUnitLabel(), 'mi');
    expect(distanceInChosenUnit(8), closeTo(4.97, 0.01));
  });

  test('the week order starts on the chosen day', () async {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    await chooseDisplayPrefs();
    expect(weekOrdered(days), days);

    await chooseDisplayPrefs(weekStart: 'sunday');
    expect(weekOrdered(days), ['S', 'M', 'T', 'W', 'T', 'F', 'S']);
    expect(displayWeekStartDay(), DateTime.sunday);

    await chooseDisplayPrefs(weekStart: 'saturday');
    expect(weekOrdered(days), ['S', 'S', 'M', 'T', 'W', 'T', 'F']);
  });
}
