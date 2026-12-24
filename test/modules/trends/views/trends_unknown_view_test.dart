// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Unknown metric shows the empty state and returns to Recovery', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 900);
    addTearDown(tester.view.reset);

    final controller = recoveryController(TrendPeriod.day);
    controller.unknownMetric.value = true;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(TdMode.light, TdDayState.on, const TrendsView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unknown metric'), findsOneWidget);
    expect(find.text('This link points nowhere.'), findsOneWidget);
    expect(find.text('metric: unknown'), findsOneWidget);
    expect(find.text('Back to Trends'), findsOneWidget);
    expect(find.byIcon(TdIcons.tags), findsNothing);
    expect(find.byIcon(TdIcons.layoutGrid), findsNothing);

    await tester.tap(find.text('Back to Trends'));
    await tester.pumpAndSettle();

    expect(find.text('Unknown metric'), findsNothing);
    expect(find.text('This link points nowhere.'), findsNothing);
    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(controller.screenState, TrendsScreenState.recoveryDay);
  });
}
