import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/core/utils/day_clocks.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';

void main() {
  test('a summary names the metric, range, extremes and gaps', () {
    expect(
      ChartCopy.summary(
        metric: 'HRV',
        from: '1 Nov',
        to: '30 Nov',
        range: ChartCopy.range('37', '58', 'ms'),
        latest: ChartCopy.latest('52', 'ms', '07:29'),
        gaps: ChartCopy.missing(5, 30),
      ),
      'HRV, 1 Nov to 30 Nov. Low 37, high 58 ms. Latest 52 ms at 07:29. '
      '5 of 30 without a reading',
    );
  });

  test('nothing measured is said once and a flat line has one value', () {
    expect(ChartCopy.summary(metric: 'HRV', range: null), 'HRV. No readings');
    expect(ChartCopy.range('97', '97', '%'), '97%');
    expect(ChartCopy.gaps(0), isNull);
    expect(ChartCopy.gaps(1), '1 gap without readings');
    expect(ChartCopy.missing(0, 7), isNull);
  });

  testWidgets('the marks and labels under a plot stay silent', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: ChartSummary(label: 'HRV. No readings', child: Text('00:00')),
      ),
    );
    expect(find.bySemanticsLabel('HRV. No readings'), findsOneWidget);
    expect(find.bySemanticsLabel('00:00'), findsNothing);
    handle.dispose();
  });

  test('a day runs from its own midnight to its last minute', () {
    expect(
      dayClocks('2026-11-30').map(formatChartTime),
      ['00:00', '06:00', '12:00', '18:00', '23:59'],
    );
    expect(dayClocks('2026-11-30').first, DateTime.utc(2026, 11, 29, 18, 30));
  });
}
