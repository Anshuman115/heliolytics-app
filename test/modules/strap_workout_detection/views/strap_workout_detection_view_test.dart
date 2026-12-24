// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_copy.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_workout_detection_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  DetectionFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: themed(mode, TdDayState.on, const StrapWorkoutDetectionView()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('not set here: no sensitivity, and it says why', (tester) async {
    await _pump(tester, DetectionFixture());

    expect(find.text(StrapWorkoutDetectionCopy.notSetHere), findsOneWidget);
    expect(find.text('Standard'), findsNothing);
    expect(find.text(StrapWorkoutDetectionCopy.notReported), findsOneWidget);
  });

  testWidgets('turning it on shows sensitivity with none chosen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final fixture = DetectionFixture(enabled: false);
    await _pump(tester, fixture);
    expect(find.text('Standard'), findsNothing);

    await tester.tap(find.byType(TdToggle));
    await tester.pumpAndSettle();

    verify(() => fixture.service.setEnabled(true)).called(1);
    expect(find.text('On'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TdToggle)),
      isSemantics(
        label: StrapWorkoutDetectionCopy.detectWorkouts,
        isToggled: true,
      ),
    );
    for (final label in const ['High', 'Standard', 'Low']) {
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(isSelected: false),
      );
    }
    handle.dispose();
  });

  testWidgets('a failed write is said on the page', (tester) async {
    final fixture = DetectionFixture(enabled: true);
    when(
      () => fixture.service.setEnabled(false),
    ).thenThrow(const StrapDetectionFailure('The strap is busy.'));
    await _pump(tester, fixture);

    await tester.tap(find.byType(TdToggle));
    await tester.pumpAndSettle();

    expect(find.text('The strap is busy.'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
  });

  for (final mode in TdMode.values) {
    testWidgets('fits 360 dp at the largest text, ${mode.name}', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(
        tester,
        DetectionFixture(
          enabled: true,
          sensitivity: StrapDetectionSensitivity.standard,
        ),
        mode: mode,
      );

      expect(tester.takeException(), isNull);
    });
  }
}
