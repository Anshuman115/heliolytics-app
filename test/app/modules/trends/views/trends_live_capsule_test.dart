// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import '../../live_glance/live_glance_test_support.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() async {
    registerFallbackValue(TrendPeriod.day);
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets('a recording capsule at 360x760 keeps the tab bar on screen', (
    tester,
  ) async {
    await _pump(tester, WorkoutSessionState.recording, asksStill: false);

    expect(tester.takeException(), isNull);
    expect(find.text('Run \u00b7 24:36'), findsOneWidget);
    expect(_navBottom(tester), lessThanOrEqualTo(760));
  });

  testWidgets('a paused capsule at 360x760 keeps the tab bar on screen', (
    tester,
  ) async {
    await _pump(
      tester,
      WorkoutSessionState.paused,
      pauses: [WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 8, 58, 36))],
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Paused for 1:24'), findsOneWidget);
    expect(_navBottom(tester), lessThanOrEqualTo(760));
  });

  testWidgets('the still question at 360x760 keeps the tab bar on screen', (
    tester,
  ) async {
    await _pump(tester, WorkoutSessionState.recording, asksStill: true);

    expect(tester.takeException(), isNull);
    expect(find.text(LiveGlanceCopy.keepGoing), findsOneWidget);
    expect(_navBottom(tester), lessThanOrEqualTo(760));
  });
}

double _navBottom(WidgetTester tester) {
  final nav = tester.getRect(find.byType(TdNav));
  expect(nav.bottom, greaterThan(0));
  return nav.bottom;
}

Future<void> _pump(
  WidgetTester tester,
  WorkoutSessionState state, {
  bool asksStill = false,
  List<WorkoutPause> pauses = const <WorkoutPause>[],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);

  if (!Get.isRegistered<ShellNavController>()) {
    Get.put<ShellNavController>(ShellNavController());
  }
  final clock = GlanceClock(DateTime.utc(2026, 12, 11, 9));
  final fixture = LiveGlanceFixture.create(
    asksStill: asksStill,
    clock: clock,
    recording: glanceRecording(clock: clock, state: state, pauses: pauses),
  );
  Get.put<LiveGlanceController>(fixture.controller);
  addTearDown(fixture.dispose);
  unawaited(fixture.controller.load());

  metricControllerSync(metric: TrendsMetric.temp, period: TrendPeriod.month);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const TrendsView(),
    ),
  );
  await tester.pump();
}
