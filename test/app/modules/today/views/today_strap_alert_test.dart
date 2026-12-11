// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/views/strap_alert_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_strap_alert.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../app/core/support/component_harness.dart';
import '../today_test_support.dart';

final Nudge _heartRate = Nudge(
  id: 'ndg_hr',
  type: 'highHeartRate',
  at: istAt(11, 42),
  value: 128,
  unit: 'bpm',
  atRest: true,
  link: const NudgeLink(dayKey: todayKey, metric: 'heartRate'),
);

final Nudge _stress = Nudge(
  id: 'ndg_stress',
  type: 'highStress',
  at: istAt(11, 20),
  value: 82,
  link: const NudgeLink(dayKey: todayKey, metric: 'stress'),
);

final Nudge _oxygen = Nudge(
  id: 'ndg_oxygen',
  type: 'spo2Dip',
  at: istAt(3, 40),
  value: 86,
  unit: '%',
  link: const NudgeLink(dayKey: todayKey, metric: 'spo2'),
);

final Nudge _rhythm = Nudge(
  id: 'ndg_rhythm',
  type: 'irregularRhythm',
  at: istAt(2, 15),
  link: const NudgeLink(dayKey: todayKey, metric: 'heartRate'),
);

class MockNudges extends Mock implements NudgesService {}

Nudges _day(List<Nudge> items) => Nudges(items: items);

void main() {
  late MockNudges nudges;
  late MockNotes notes;

  setUp(() {
    nudges = MockNudges();
    notes = MockNotes();
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => const DayNotes(dayKey: todayKey, notes: {}));
  });

  StrapAlertController build(List<Nudge> alerts) {
    when(
      () => nudges.fetchHealthDay(any()),
    ).thenAnswer((_) async => _day(alerts));
    return StrapAlertController(
      nudges: nudges,
      notes: notes,
      dayKey: todayKey,
      now: fixedNow,
    );
  }

  Future<StrapAlertController> pumpCard(
    WidgetTester tester,
    List<Nudge> alerts,
  ) async {
    final controller = build(alerts);
    Get.put(controller);
    addTearDown(() => Get.delete<StrapAlertController>(force: true));
    await controller.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themed(
            TdMode.light,
            TdDayState.on,
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StrapAlertCard(controller: controller),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const SizedBox.shrink(),
                        StrapAlertSheetLayer(controller: controller),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('a high heart rate names the value and the rest', (tester) async {
    await pumpCard(tester, [_heartRate]);
    expect(find.text('High heart rate, 128 bpm'), findsOneWidget);
    expect(find.text('At rest · 11:42'), findsOneWidget);
  });

  testWidgets('a low blood oxygen names the night', (tester) async {
    await pumpCard(tester, [_oxygen]);
    expect(find.text('Low blood oxygen, 86%'), findsOneWidget);
    expect(find.text('While asleep · 03:40'), findsOneWidget);
  });

  testWidgets('a high stress names the tap', (tester) async {
    await pumpCard(tester, [_stress]);
    expect(find.text('High stress, 82'), findsOneWidget);
    expect(find.text('At 11:20 · tap to see'), findsOneWidget);
  });

  testWidgets('an irregular rhythm says it is not a diagnosis', (tester) async {
    await pumpCard(tester, [_rhythm]);
    expect(find.text(StrapAlertCopy.irregularTitle), findsOneWidget);
    expect(find.text('02:15 · not a diagnosis'), findsOneWidget);
  });

  testWidgets('a day without alerts draws the shield row', (tester) async {
    await pumpCard(tester, const []);
    expect(find.text(StrapAlertCopy.noneTitle), findsOneWidget);
    expect(find.text(StrapAlertCopy.noneSubtitle), findsOneWidget);
    expect(find.text('+1'), findsNothing);
  });

  testWidgets('the row counts the alerts behind it', (tester) async {
    await pumpCard(tester, [_heartRate, _stress]);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('the row opens the all alerts sheet and Done closes it', (
    tester,
  ) async {
    final controller = await pumpCard(tester, [_heartRate, _stress]);
    await tester.tap(find.text('High heart rate, 128 bpm'));
    await tester.pumpAndSettle();
    expect(controller.sheetOpen.value, isTrue);
    expect(find.text(StrapAlertCopy.sheetCaption), findsOneWidget);
    expect(find.text('2 alerts today'), findsOneWidget);
    expect(find.text('High stress, 82'), findsOneWidget);
    await tester.tap(find.text(StrapAlertCopy.done));
    await tester.pumpAndSettle();
    expect(controller.sheetOpen.value, isFalse);
    expect(find.text(StrapAlertCopy.sheetCaption), findsNothing);
  });

  testWidgets('a sheet row opens that alert in Trends', (tester) async {
    final controller = build([_stress]);
    Get.put(controller);
    addTearDown(() => Get.delete<StrapAlertController>(force: true));
    await controller.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themed(
            TdMode.light,
            TdDayState.on,
            Stack(
              fit: StackFit.expand,
              children: [
                const SizedBox.shrink(),
                StrapAlertSheetLayer(controller: controller),
              ],
            ),
          ),
        ),
        getPages: [
          GetPage<void>(
            name: Routes.trends,
            page: () => const Text('stress page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    controller.openSheet();
    await tester.pumpAndSettle();
    await tester.tap(find.text('High stress, 82').last);
    await tester.pumpAndSettle();
    expect(find.text('stress page'), findsOneWidget);
  });
}
