// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';
import 'package:heliolytics/app/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import 'sleep_rows_test_support.dart';

Future<void> _pump(WidgetTester tester, Widget view) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, view),
      ),
    ),
  );
  await tester.pumpAndSettle();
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
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  testWidgets('the off state draws the switch off and the plan wake', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.off().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.off);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Strap buzzes at wake time'), findsOneWidget);
    expect(find.text('wake buzz'), findsOneWidget);
    expect(find.text('No days'), findsOneWidget);
    expect(find.text('plan wake is 06:30'), findsOneWidget);
    expect(find.text('Turn on \u00b7 06:30'), findsOneWidget);
    expect(find.byIcon(TdIcons.trash2), findsNothing);
  });

  testWidgets('the on state draws the time, the repeat days and the pattern', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.on().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.on);
    expect(find.text('06:30'), findsNWidgets(2));
    expect(find.text('Tap the strap to stop it'), findsOneWidget);
    expect(find.text('weekdays'), findsOneWidget);
    expect(find.text('Weekdays'), findsOneWidget);
    expect(find.text('Rise'), findsOneWidget);
    expect(find.text('tap the strap to stop'), findsOneWidget);
    expect(find.byIcon(TdIcons.trash2), findsOneWidget);
    expect(find.textContaining('Turn on'), findsNothing);
  });

  testWidgets('the strap lost state draws the banner and the retry', (
    tester,
  ) async {
    final controller = WakeBuzzFixture.strapLost().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.strapLost);
    expect(find.text('not on strap'), findsOneWidget);
    expect(find.text('Strap not found'), findsOneWidget);
    expect(find.text("Alarm isn't on the strap."), findsOneWidget);
    expect(find.text('Find'), findsOneWidget);
    expect(find.text('Retry on strap'), findsOneWidget);
  });

  testWidgets('a failed plan read draws the retry', (tester) async {
    final controller = WakeBuzzFixture.failed().put();

    await _pump(tester, const WakeBuzzView());

    expect(controller.pageState, WakeBuzzPageState.failed);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('turning the switch on stores the choice', (tester) async {
    final fixture = WakeBuzzFixture.off();
    final controller = fixture.put();

    await _pump(tester, const WakeBuzzView());
    await tester.tap(find.byType(TdToggle).first);
    await tester.pumpAndSettle();

    expect(controller.enabled.value, isTrue);
    expect(fixture.store.values['wake_buzz'], '1');
  });
}
