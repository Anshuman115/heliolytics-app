// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

import '../../../../app/core/support/component_harness.dart';

void main() {
  setUpAll(loadOpenPencilFonts);

  testWidgets('a phone elliptical row is titled by the catalog and has no km', (
    tester,
  ) async {
    final activity = ActivityMetric(
      kind: ActivityKind.workout,
      dayKey: '2026-12-19',
      startedAt: DateTime.utc(2026, 12, 19, 4),
      endedAt: DateTime.utc(2026, 12, 19, 4, 30),
      durationSec: 1800,
      sportType: 0,
      sportName: '',
      sportId: 'elliptical',
      distanceM: 0,
      hasDetail: true,
    );

    tester.view.physicalSize = const Size(360, 120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Scaffold(body: Center(child: TodayActivityRow(activity: activity))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Elliptical'), findsOneWidget);
    expect(find.textContaining('0.0 km'), findsNothing);
    expect(find.textContaining('km'), findsNothing);
  });
}
