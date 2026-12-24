// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show TextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/feedback.dart';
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

  testWidgets('the dots guide opens the FAQ and the feedback form', (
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
    expect(find.text('Send feedback'), findsOneWidget);
  });

  testWidgets('the form sends the note and shows the sent frame', (
    tester,
  ) async {
    final fixture = HelpViewFixture.form();
    await _pump(tester, fixture);

    expect(find.text('Tell us'), findsOneWidget);
    expect(find.text('38 / 500'), findsOneWidget);
    expect(find.text('Attach app log'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);

    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    verify(() => fixture.feedback.submit(any())).called(1);
    expect(find.text('Thanks'), findsOneWidget);
    expect(find.text('Feedback sent'), findsOneWidget);
    expect(find.text('Log attached'), findsOneWidget);
    expect(await fixture.pending.read(), isNull);
  });

  testWidgets('the failed frame keeps the note and retries it', (tester) async {
    final fixture = await HelpViewFixture.failed();
    await _pump(tester, fixture);

    expect(find.text("Couldn't send"), findsWidgets);
    expect(find.text('Saved here to resend'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(await fixture.pending.read(), isNotNull);

    when(
      () => fixture.feedback.submit(any()),
    ).thenAnswer((_) async => const FeedbackReply(id: 'fb_02', received: true));

    await tester.tap(find.widgetWithText(TdButton, 'Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Thanks'), findsOneWidget);
    expect(await fixture.pending.read(), isNull);
  });

  testWidgets('Android back steps to the dots guide, keeping the note', (
    tester,
  ) async {
    final fixture = HelpViewFixture.form();
    await _pump(tester, fixture);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Read the dots'), findsOneWidget);
    expect(fixture.controller.text.value, isNotEmpty);
  });

  testWidgets('the sent frame leaves on Done', (tester) async {
    final fixture = await HelpViewFixture.sent();
    await _pump(tester, fixture);

    expect(find.text('Thanks'), findsOneWidget);
    expect(find.text('we read every one'), findsOneWidget);
    expect(find.text('Sleep strip is hard to read at night.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TdButton, 'Done'));
    await tester.pumpAndSettle();

    expect(find.text('Read the dots'), findsOneWidget);
  });

  testWidgets('the note field stops at 500 characters', (tester) async {
    final fixture = HelpViewFixture.form();
    await _pump(tester, fixture);

    await tester.enterText(find.byType(TextField), 'a' * 600);
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, hasLength(500));
  });
}
