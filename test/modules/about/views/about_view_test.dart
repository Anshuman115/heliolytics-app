// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/about/controllers/about_controller.dart';
import 'package:heliolytics/modules/about/views/about_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../about_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  AboutController controller, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const AboutView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('the about state shows the OpenPencil texts and parts', (
      tester,
    ) async {
      final controller = await AboutFixture().loaded();
      await _pump(tester, controller, mode: mode);

      expect(find.text('About'), findsOneWidget);
      expect(find.bySemanticsLabel(TdBrandMark.semanticsLabel), findsOneWidget);
      expect(find.text('v1.0.2'), findsOneWidget);
      expect(find.text('Build 3'), findsOneWidget);
      expect(find.text('A quieter read on recovery.'), findsOneWidget);
      expect(find.text('Version'), findsOneWidget);
      expect(find.text('1.0.2 (3)'), findsOneWidget);
      expect(find.text('Platform'), findsOneWidget);
      expect(find.text('Android'), findsOneWidget);
      expect(find.text('Strap'), findsOneWidget);
      expect(find.text('Helio Band ..A3F2'), findsOneWidget);
      expect(find.text('Updates'), findsOneWidget);
      expect(find.text('MADE WITH'), findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('Thirty Dots concept.'), findsOneWidget);
      expect(find.text('Flutter · Lucide · Space Grotesk'), findsOneWidget);
      expect(find.text('made for one strap'), findsOneWidget);
    });

    testWidgets('the Updates entry names a newer version', (tester) async {
      final controller = await AboutFixture(
        newest: const AppRelease(version: '1.0.10'),
      ).loaded();
      await _pump(tester, controller, mode: mode);

      expect(find.text('1.0.10 available'), findsOneWidget);
    });

    testWidgets('the Updates entry opens Updates', (tester) async {
      await AboutFixture().loaded();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(mode, TdDayState.on, const AboutView()),
          ),
          getPages: [
            GetPage<void>(
              name: Routes.updates,
              page: () => const Text('updates page'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Updates'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.updates);
    });
  }

  testWidgets('the usage switch starts on and turns sharing off', (
    tester,
  ) async {
    final fixture = AboutFixture();
    await _pump(tester, await fixture.loaded());

    expect(find.textContaining('Never your health data.'), findsOneWidget);
    expect(tester.widget<TdToggle>(find.byType(TdToggle)).value, isTrue);

    await tester.tap(find.byType(TdToggle));
    await tester.pumpAndSettle();

    expect(tester.widget<TdToggle>(find.byType(TdToggle)).value, isFalse);
    expect(fixture.usage.shared.value, isFalse);
  });

  testWidgets('a build that sends nothing has no usage switch', (tester) async {
    await _pump(tester, await AboutFixture(siteId: '').loaded());

    expect(find.text('Share app usage'), findsNothing);
    expect(find.text('MADE WITH'), findsOneWidget);
  });

  testWidgets('no version known hides the figures but keeps the card', (
    tester,
  ) async {
    final controller = await AboutFixture(
      version: installedVersion(version: '', build: ''),
    ).loaded();
    await _pump(tester, controller);

    expect(controller.pageState, AboutPageState.noVersion);
    expect(find.text('v1.0.2'), findsNothing);
    expect(find.text('Build 3'), findsNothing);
    expect(find.text('Helio Band ..A3F2'), findsOneWidget);
    expect(find.text('Updates'), findsOneWidget);
  });
}
