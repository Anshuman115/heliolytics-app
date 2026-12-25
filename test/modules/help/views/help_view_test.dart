import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/help/views/help_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../help_view_support.dart';
import '../../../core/support/component_harness.dart';

Future<void> _pump(WidgetTester tester, HelpViewFixture fixture) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(720, 1520);
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const HelpView(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the dots guide opens the FAQ', (
    tester,
  ) async {
    final fixture = HelpViewFixture.dots();
    await _pump(tester, fixture);

    expect(find.text('Read the dots'), findsOneWidget);
    expect(find.text('One dot a day. Thirty days.'), findsOneWidget);
    expect(find.text('Recovered'), findsOneWidget);
    expect(find.text('Still counting'), findsOneWidget);

    await tester.tap(find.text('FAQ'));
    await tester.pumpAndSettle();

    expect(find.text('1 answer'), findsOneWidget);
    expect(find.text('Search help'), findsNothing);
    expect(find.text('Why is today a ring?'), findsOneWidget);
    expect(find.text('Where is my data kept?'), findsNothing);

    await tester.tap(find.text('Why is today a ring?'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'A ring means fair: a steady day. Filled is good, pale is low. Today glows until sleep is scored.',
      ),
      findsOneWidget,
    );
    expect(find.text('a ring is fair'), findsOneWidget);
  });

  testWidgets('Android back steps from an answer to the dots guide', (
    tester,
  ) async {
    await _pump(tester, HelpViewFixture.answer());

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 answer'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Read the dots'), findsOneWidget);
  });

  testWidgets('the GitHub Issues row opens the repository issues', (
    tester,
  ) async {
    final fixture = HelpViewFixture.dots();
    await _pump(tester, fixture);

    await tester.tap(find.text('GitHub Issues'));
    await tester.pumpAndSettle();

    expect(fixture.opened, [
      Uri.parse('https://github.com/Anshuman115/heliolytics-app/issues'),
    ]);
  });
}
