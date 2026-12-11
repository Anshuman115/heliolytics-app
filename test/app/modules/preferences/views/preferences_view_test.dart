// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_copy.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../preferences_test_support.dart';

Future<PreferencesController> _pump(
  WidgetTester tester,
  PreferencesFixture fixture,
) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const PreferencesView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  tearDown(resetGetx);

  testWidgets('the metric draft draws its preview and summaries', (
    tester,
  ) async {
    await _pump(tester, PreferencesFixture.unitsMetric());

    expect(find.text(PreferencesCopy.metric), findsNWidgets(2));
    expect(find.text('cm · kg · km'), findsNWidgets(2));
    expect(find.text('178 cm · 72 kg · 4.2 km'), findsOneWidget);
    expect(find.text('Plain numbers · Auto'), findsOneWidget);
    expect(find.text(PreferencesCopy.profileExtrasValue), findsOneWidget);
  });

  testWidgets('the imperial draft swaps the hero word and preview', (
    tester,
  ) async {
    await _pump(tester, PreferencesFixture.unitsImperial());

    expect(find.text(PreferencesCopy.imperial), findsNWidgets(2));
    expect(find.text('5′10″ · 159 lb · 2.6 mi'), findsOneWidget);
    expect(find.text('ft · lb · mi'), findsNWidgets(2));
  });

  testWidgets('the time draft draws the clock and the wake line', (
    tester,
  ) async {
    await _pump(tester, PreferencesFixture.time());

    expect(find.text('10:58 pm'), findsNWidgets(2));
    expect(find.text('12-hour clock · wake 6:44 am'), findsOneWidget);
  });

  testWidgets('the week draft draws the seven-day strip', (tester) async {
    await _pump(tester, PreferencesFixture.week());

    expect(find.text(PreferencesCopy.weekSunday), findsWidgets);
    expect(find.text('Weeks run Sun to Sat'), findsOneWidget);
    expect(find.byType(TdDot), findsNWidgets(7));
  });

  testWidgets('a saved draft pins the toast', (tester) async {
    await _pump(tester, PreferencesFixture.saved());

    expect(find.text(PreferencesCopy.savedToast), findsOneWidget);
    expect(find.text(PreferencesCopy.imperial), findsNWidgets(2));
  });

  testWidgets('a failed save offers Retry and says nothing saved', (
    tester,
  ) async {
    await _pump(tester, PreferencesFixture.saveFailed());

    expect(find.text(PreferencesCopy.failedTitle), findsOneWidget);
    expect(find.text(PreferencesCopy.failedSub), findsOneWidget);
    expect(find.text(PreferencesCopy.retry), findsOneWidget);
    expect(find.text(PreferencesCopy.notSaved), findsOneWidget);
    expect(find.text(PreferencesCopy.savedToast), findsNothing);
  });

  testWidgets('a pending profile draws the loading copy and skeletons', (
    tester,
  ) async {
    await _pump(tester, PreferencesFixture.loading());

    expect(find.text(PreferencesCopy.reading), findsOneWidget);
    expect(find.text(PreferencesCopy.appearance), findsOneWidget);
    expect(find.text(PreferencesCopy.metric), findsNothing);
  });

  testWidgets('the Profile extras row opens /profile/extras', (tester) async {
    PreferencesFixture.unitsMetric().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.preferences,
        getPages: [
          GetPage<void>(
            name: Routes.preferences,
            page: () => const PreferencesView(),
          ),
          GetPage<void>(
            name: Routes.profileExtras,
            page: () => const Text('profile extras page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(PreferencesCopy.profileExtras));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.profileExtras);
    expect(find.text('profile extras page'), findsOneWidget);
  });
}
