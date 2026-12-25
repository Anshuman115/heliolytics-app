// ignore_for_file: deprecated_member_use

import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/modules/health_metrics/controllers/time_to_recover_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<TimeToRecoverController> _pump(
  WidgetTester tester,
  RecoveryFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const TimeToRecoverView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a note that answers after the window still shows', (
    tester,
  ) async {
    final controller = await _pump(tester, RecoveryFixture.hoursLeft());

    controller.dayNotes.value = const DayNotes(
      dayKey: healthDayKey,
      notes: {TimeToRecoverController.hoursLeftSlot: 'walks are fine'},
    );
    await tester.pump();

    expect(find.text('walks are fine'), findsOneWidget);
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the hours-left frame draws the window', (
      tester,
    ) async {
      await _pump(tester, RecoveryFixture.hoursLeft(), mode: mode);

      expect(find.text(TimeToRecoverCopy.title), findsOneWidget);
      expect(find.text(TimeToRecoverCopy.caption), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text(TimeToRecoverCopy.hoursLeftUnit), findsOneWidget);
      expect(find.text(TimeToRecoverCopy.readyBy), findsOneWidget);
      expect(find.text('05:52'), findsOneWidget);
      expect(find.text('Tue'), findsOneWidget);
      expect(find.text('22 H WINDOW'), findsOneWidget);
      expect(find.text('13 h done'), findsOneWidget);
      expect(find.text('Mon 30 Nov'), findsOneWidget);
      expect(
        find.text('After Outdoor Running \u00b7 ended 07:52'),
        findsOneWidget,
      );
      expect(find.text('walks are fine'), findsOneWidget);
      expect(find.text(TimeToRecoverCopy.recentWorkouts), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });
  }

  testWidgets('the recovered frame draws the Ready word and its chip', (
    tester,
  ) async {
    await _pump(tester, RecoveryFixture.recovered());

    expect(find.text(TimeToRecoverCopy.readyWord), findsOneWidget);
    expect(find.text('Recovered 05:52'), findsOneWidget);
    expect(find.text('22 h done'), findsOneWidget);
    expect(find.text('Since Tue 05:52'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Mon 07:52'), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.goodToGo), findsOneWidget);
  });

  testWidgets('the workouts row opens each workout with its own window', (
    tester,
  ) async {
    await _pump(tester, RecoveryFixture.hoursLeft());

    await tester.tap(find.text(TimeToRecoverCopy.recentWorkouts));
    await tester.pumpAndSettle();

    expect(find.text(TimeToRecoverCopy.onItsOwn), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Yoga'), findsOneWidget);
    expect(find.text('Walking \u00b7 auto'), findsOneWidget);
    expect(find.text('9 h left'), findsOneWidget);
    expect(find.text('3 h left'), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.done), findsOneWidget);
    expect(find.text('Ended 07:52 \u00b7 22 h'), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.longestSetsTime), findsOneWidget);
    expect(find.text('Ready Tue 05:52'), findsOneWidget);
  });

  testWidgets('a day with no workout asks for one', (tester) async {
    await _pump(tester, RecoveryFixture.noWorkout());

    expect(find.text(TimeToRecoverCopy.noRecentWorkout), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.restCountsToo), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.windowPlaceholder), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.showsAfterNext), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.startWorkout), findsOneWidget);
  });

  testWidgets('a failed read draws the notice and retries', (tester) async {
    final fixture = RecoveryFixture.failed();
    await _pump(tester, fixture);

    expect(find.text(TimeToRecoverCopy.couldNotLoad), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.title), findsWidgets);
    expect(find.text(TimeToRecoverCopy.nothingToShow), findsOneWidget);
    expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
    expect(find.byType(TimeToRecoverStatusCard), findsOneWidget);

    await tester.tap(find.text(HealthMetricsCopy.retry));
    await tester.pumpAndSettle();

    verify(() => fixture.summaryService.fetchDay(healthDayKey)).called(2);
  });

  testWidgets('the saved copy names its clock', (tester) async {
    await _pump(tester, RecoveryFixture.offline());

    expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
    expect(find.text('Saved copy \u00b7 21:02'), findsOneWidget);
    expect(find.text(TimeToRecoverCopy.savedCopy), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('a pending read draws the skeleton cards', (tester) async {
    await _pump(tester, RecoveryFixture.loading());

    expect(find.byType(TimeToRecoverSkeleton), findsOneWidget);
  });

  testWidgets('Android back closes the workouts list first', (tester) async {
    await _pump(tester, RecoveryFixture.hoursLeft());
    await tester.tap(find.text(TimeToRecoverCopy.recentWorkouts));
    await tester.pumpAndSettle();
    expect(find.text(TimeToRecoverCopy.longestSetsTime), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text(TimeToRecoverCopy.longestSetsTime), findsNothing);
  });

  testWidgets('the saved copy draws no chevron on recent workouts', (
    tester,
  ) async {
    await _pump(tester, RecoveryFixture.offline());

    expect(find.text(TimeToRecoverCopy.recentWorkouts), findsOneWidget);
    expect(find.byIcon(TdIcons.chevronRight), findsNothing);
  });
}
