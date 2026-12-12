import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/utils/unit_formatters.dart';

void main() {
  test('height reads in centimetres or feet and inches', () {
    expect(formatHeight(178, imperial: false), '178 cm');
    expect(formatHeight(178, imperial: true), '5′10″');
  });

  test('feet and inches carry twelve inches into the next foot', () {
    expect(formatHeight(182.88, imperial: true), '6′0″');
  });

  test('weight reads in kilograms or pounds', () {
    expect(formatWeight(72, imperial: false), '72 kg');
    expect(formatWeight(72, imperial: true), '159 lb');
  });

  test('distance reads in kilometres or miles with one decimal', () {
    expect(formatDistance(4200, imperial: false), '4.2 km');
    expect(formatDistance(4200, imperial: true), '2.6 mi');
  });

  test('missing values read as a dash', () {
    expect(formatHeight(null, imperial: false), '—');
    expect(formatWeight(null, imperial: true), '—');
    expect(formatDistance(null, imperial: false), '—');
    expect(formatPlanClock(null, hour24: true), '—');
  });

  test('the clock follows the chosen format', () {
    final now = DateTime(2026, 12, 11, 22, 58);
    expect(formatClock(now, hour24: true), '22:58');
    expect(formatClock(now, hour24: false), '10:58 pm');
  });

  test('a plan time keeps its own clock and no date', () {
    expect(formatPlanClock('06:44', hour24: false), '6:44 am');
    expect(formatPlanClock('06:44', hour24: true), '06:44');
    expect(formatPlanClock('6:44', hour24: true), '06:44');
    expect(formatPlanClock('nope', hour24: true), '—');
    expect(formatPlanClock('24:10', hour24: true), '—');
  });

  test('the units line names the three units', () {
    expect(unitsSummary(imperial: false), 'cm · kg · km');
    expect(unitsSummary(imperial: true), 'ft · lb · mi');
  });
}
