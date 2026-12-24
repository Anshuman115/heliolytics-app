// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_copy.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import '../all_metrics_test_support.dart';

const String _otherPage = '/other';
const String _metricsPage = '/metrics';

/// All metrics pushed over a plain page, so a back press can be told from a
/// keyboard dismissal.
Future<AllMetricsFixture> _pump(
  WidgetTester tester, {
  bool collapsedAll = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  final fixture = AllMetricsFixture()..collapsedAll = collapsedAll;
  fixture.register();
  await tester.pumpWidget(
    GetMaterialApp(
      initialRoute: _otherPage,
      getPages: [
        GetPage<void>(name: _otherPage, page: () => const Text('other page')),
        GetPage<void>(
          name: _metricsPage,
          page: () =>
              themed(TdMode.light, TdDayState.on, const AllMetricsView()),
        ),
        GetPage<void>(
          name: Routes.healthFloors,
          page: () => const Text('floors page'),
        ),
        GetPage<void>(
          name: Routes.healthOnYourFeet,
          page: () => const Text('feet page'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  unawaited(Get.toNamed<void>(_metricsPage));
  await tester.pumpAndSettle();
  return fixture;
}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String letters) async {
  for (final letter in letters.split('')) {
    // The row units also read 'h', so take the key, the last match in the tree.
    await tester.tap(find.text(letter).last);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('tapping the empty search opens the keyboard', (tester) async {
    final fixture = await _pump(tester);
    expect(find.text(AllMetricsCopy.keyboardSearch), findsNothing);

    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();

    expect(fixture.controller.searchFocused.value, isTrue);
    expect(find.text(AllMetricsCopy.keyboardSearch), findsOneWidget);
    expect(find.text('Recovery'), findsWidgets);
  });

  testWidgets('typing filters the rows and clearing brings them back', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();

    await _type(tester, 'hrv');

    expect(fixture.controller.query.value, 'hrv');
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Steps'), findsNothing);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(TdIcons.delete));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(fixture.controller.query.value, isEmpty);
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text(AllMetricsCopy.keyboardSearch), findsOneWidget);
  });

  testWidgets('a word with no match shows no results and Clear search resets', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();

    await _type(tester, 'zzz');

    expect(find.text(AllMetricsCopy.noResultTitle('zzz')), findsOneWidget);

    await tester.ensureVisible(find.text(AllMetricsCopy.clearSearch));
    await tester.tap(find.text(AllMetricsCopy.clearSearch));
    await tester.pumpAndSettle();

    expect(fixture.controller.query.value, isEmpty);
    expect(find.text(AllMetricsCopy.noResultTitle('zzz')), findsNothing);
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text(AllMetricsCopy.keyboardSearch), findsNothing);
  });

  testWidgets('shift and numbers can find SpO2', (tester) async {
    final fixture = await _pump(tester);
    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.arrowBigUp));
    await tester.pump();
    await _type(tester, 'SPO');
    await tester.tap(find.text(AllMetricsCopy.keyboardNumbers));
    await tester.pump();
    await _type(tester, '2');
    expect(fixture.controller.query.value, 'SPO2');
    expect(find.text('SpO2'), findsOneWidget);
    expect(find.text('Steps'), findsNothing);
  });

  testWidgets('the search key closes the keyboard and keeps the matches', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();
    await _type(tester, 'hrv');

    await tester.tap(find.text(AllMetricsCopy.keyboardSearch));
    await tester.pumpAndSettle();

    expect(find.text(AllMetricsCopy.keyboardSearch), findsNothing);
    expect(fixture.controller.query.value, 'hrv');
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Steps'), findsNothing);
  });

  testWidgets('back closes the keyboard first, then leaves', (tester) async {
    await _pump(tester);
    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();
    expect(find.text(AllMetricsCopy.keyboardSearch), findsOneWidget);

    await _systemBack(tester);

    expect(find.text(AllMetricsCopy.keyboardSearch), findsNothing);
    expect(Get.currentRoute, _metricsPage);

    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text(AllMetricsCopy.keyboardSearch), findsNothing);
    expect(Get.currentRoute, _metricsPage);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, _otherPage);
  });

  testWidgets('the Floors and On your feet rows draw, search and open', (
    tester,
  ) async {
    final fixture = await _pump(tester);

    expect(find.text('Floors'), findsOneWidget);
    expect(find.text('On your feet'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('9 h 40'), findsOneWidget);

    await tester.tap(find.text(AllMetricsCopy.searchHint));
    await tester.pumpAndSettle();
    await _type(tester, 'floor');

    expect(fixture.controller.query.value, 'floor');
    expect(find.text('Floors'), findsOneWidget);
    expect(find.text('Steps'), findsNothing);

    await tester.tap(find.text('Floors'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.floors(allMetricsDayKey));
    expect(find.text('floors page'), findsOneWidget);

    Get.back<void>();
    await tester.pumpAndSettle();
    fixture.controller.clearQuery();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('On your feet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('On your feet'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.onYourFeet(allMetricsDayKey));
    expect(find.text('feet page'), findsOneWidget);
  });

  testWidgets('a closed group opens by itself and the others stay closed', (
    tester,
  ) async {
    final fixture = await _pump(tester, collapsedAll: true);
    expect(find.text('Steps'), findsNothing);

    await tester.tap(find.text(AllMetricsCopy.groupTitle(AllMetricGroup.body)));
    await tester.pumpAndSettle();

    expect(fixture.controller.isCollapsed(AllMetricGroup.body), isFalse);
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('Energy'), findsNothing);
    expect(find.text('Steps'), findsNothing);
    expect(
      find.text(AllMetricsCopy.groupTitle(AllMetricGroup.recovery)),
      findsOneWidget,
    );
  });

  testWidgets('a search hides the collapse toggle it would ignore', (
    tester,
  ) async {
    final fixture = await _pump(tester);
    expect(find.byIcon(TdIcons.chevronsUpDown), findsOneWidget);

    fixture.controller.query.value = 'h';
    await tester.pumpAndSettle();

    expect(find.byIcon(TdIcons.chevronsUpDown), findsNothing);
  });
}
