// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/nudges.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';
import 'package:heliolytics/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/modules/today/views/strap_alert_copy.dart';
import 'package:heliolytics/modules/today/views/today_strap_alert.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';

import '../../../core/support/component_harness.dart';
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

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockShell extends Mock
    with _ServiceLifecycle
    implements ShellNavController {}

Nudges _day(List<Nudge> items) => Nudges(items: items);

void main() {
  late MockNudges nudges;

  setUp(() {
    registerFallbackValue(NavTab.today);
    nudges = MockNudges();
  });

  StrapAlertController build(List<Nudge> alerts) {
    when(
      () => nudges.fetchHealthDay(any(), allowFixture: false),
    ).thenAnswer((_) async => _day(alerts));
    return StrapAlertController(
      nudges: nudges,
      notes: Rxn<DayNotes>(),
      selectedDay: todayKey.obs,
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

  testWidgets('a route the server does not serve draws no row', (tester) async {
    final controller = build(const []);
    when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
      (_) => Future<Nudges>.error(
        const ApiException(
          type: ApiFailureType.notFound,
          path: '/api/nudges',
        ),
      ),
    );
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
              child: StrapAlertCard(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.status.value, LoadStatus.ready);
    expect(find.text(StrapAlertCopy.noneTitle), findsNothing);
    expect(find.text(StrapAlertCopy.noneSubtitle), findsNothing);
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
    final nav = _MockShell();
    when(
      () => nav.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(nav);
    addTearDown(() => Get.delete<ShellNavController>(force: true));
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
            Stack(
              fit: StackFit.expand,
              children: [
                const SizedBox.shrink(),
                StrapAlertSheetLayer(controller: controller),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.openSheet();
    await tester.pumpAndSettle();
    await tester.tap(find.text('High stress, 82').last);
    await tester.pumpAndSettle();
    verify(
      () => nav.open(
        NavTab.trends,
        metric: 'stress',
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.day,
      ),
    ).called(1);
  });

  testWidgets('Alert settings closes the sheet and opens band alerts', (
    tester,
  ) async {
    final controller = build([_stress]);
    await controller.load();
    await tester.pumpWidget(
      GetMaterialApp(
        getPages: [
          GetPage<void>(
            name: Routes.bandAlerts,
            page: () => const Text('band alerts page'),
          ),
        ],
        home: themed(
          TdMode.light,
          TdDayState.on,
          StrapAlertSheetLayer(controller: controller),
        ),
      ),
    );
    controller.openSheet();
    await tester.pumpAndSettle();

    await tester.tap(find.text(StrapAlertCopy.alertSettings));
    await tester.pumpAndSettle();

    expect(find.text('band alerts page'), findsOneWidget);
    expect(controller.sheetOpen.value, isFalse);
  });

  testWidgets('an alert with nowhere to go draws no chevron', (tester) async {
    final controller = await pumpCard(tester, [
      Nudge(id: 'ndg', type: 'highStress', at: istAt(11, 20), value: 82),
    ]);
    controller.openSheet();
    await tester.pumpAndSettle();

    // The only chevron left is the row's on the card behind the sheet.
    expect(find.byIcon(TdIcons.chevronRight), findsOneWidget);
  });
}
