// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/bindings/morning_summary_binding.dart';
import 'package:heliolytics/app/modules/sleep_plan/bindings/wake_buzz_binding.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/sleep_plan/views/sleep_plan_view_support.dart';
import '../modules/sleep_plan/views/sleep_rows_test_support.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [onboardingProvider.overrideWith(_Onboarded.new)],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  setUpAll(_loadAppFonts);
  tearDown(() {
    resetGetx();
    container.dispose();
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

  testWidgets('both routes are registered with their bindings', (tester) async {
    expect(page(Routes.sleepWakeBuzz).binding, isA<WakeBuzzBinding>());
    expect(page(Routes.sleepMorning).binding, isA<MorningSummaryBinding>());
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
}
