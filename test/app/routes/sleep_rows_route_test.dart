// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_reminder_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/routes/release_hidden.dart';

import '../core/support/component_harness.dart';
import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../modules/sleep_plan/views/sleep_plan_view_support.dart';
import '../modules/sleep_plan/views/sleep_rows_test_support.dart';
import '../modules/sleep_plan/views/wind_down_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  setUpAll(loadOpenPencilFonts);
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  GetPage<void> page(String name) =>
      AppPages.pages.firstWhere((page) => page.name == name);

  Future<void> openRoute(WidgetTester tester, String route) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          page(route.split('?').first),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(route);
    await tester.pumpAndSettle();
  }

  testWidgets('the wake buzz route opens over the services', (tester) async {
    WakeBuzzFixture.on().registerServices();

    await openRoute(tester, Routes.sleepWakeBuzz);

    expect(find.byType(WakeBuzzView), findsOneWidget);
    expect(find.text('06:30'), findsNWidgets(2));
  });

  testWidgets('the morning route reads the day from the query', (tester) async {
    MorningSummaryFixture.hit().registerServices();

    await openRoute(
      tester,
      '${Routes.sleepMorning}?${Routes.dayKeyParam}=2026-11-30',
    );

    expect(find.byType(MorningSummaryView), findsOneWidget);
    expect(find.text('MON 30 NOV'), findsOneWidget);
  });

  testWidgets('the sleep plan wake buzz row opens the wake buzz page', (
    tester,
  ) async {
    SleepPlanFixture.set().put();
    WakeBuzzFixture.on().registerServices();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SleepPlanView(),
        getPages: [page(Routes.sleepWakeBuzz)],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(SleepPlanCopy.wakeBuzz));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.sleepWakeBuzz);
    expect(find.byType(WakeBuzzView), findsOneWidget);
    expect(find.text(MorningSummaryCopy.title), findsNothing);
  });

  testWidgets('the sleep plan wind down row shows the switch state', (
    tester,
  ) async {
    SleepPlanFixture.set().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SleepPlanView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('22:00 \u00b7 Off'), findsOneWidget);
  });

  testWidgets('the sleep plan wind down row opens the wind down page', (
    tester,
  ) async {
    SleepPlanFixture.windDownEntry().put();
    WindDownFixture.on().registerServices();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SleepPlanView(),
        getPages: [page(Routes.windDown)],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('22:00 \u00b7 On'), findsOneWidget);
    await tester.tap(find.text(SleepPlanCopy.windDown));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.windDown);
    expect(find.byType(WindDownReminderView), findsOneWidget);
  });

  testWidgets('a build outside debug draws no wake buzz row on the plan', (
    tester,
  ) async {
    debugSetRelease(true);
    SleepPlanFixture.set().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SleepPlanView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(SleepPlanCopy.wake), findsOneWidget);
    expect(find.text(SleepPlanCopy.windDown), findsOneWidget);
    expect(find.text(SleepPlanCopy.wakeBuzz), findsNothing);
  });
}
