// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/strap_hr_alerts/views/strap_hr_alerts_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_hr_alerts_test_support.dart';

Future<HrAlertsFixture> _pump(
  WidgetTester tester,
  HrAlertsFixture fixture, {
  TdMode mode = TdMode.light,
  double textScale = 1,
  double height = 760,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(360, height);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: themeWithoutMaterial(
        mode,
        TdDayState.on,
        const StrapHrAlertsView(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('thresholds shows the band, both alerts and measuring', (
    tester,
  ) async {
    await _pump(tester, HrAlertsFixture());
    expect(find.text('Heart-rate alerts'), findsOneWidget);
    expect(find.text('45\u2013150'), findsOneWidget);
    expect(find.text('buzz outside band'), findsOneWidget);
    expect(find.text('BAND \u00b7 BPM'), findsOneWidget);
    expect(find.text('40\u2013200'), findsOneWidget);
    expect(find.text('40'), findsWidgets);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('200'), findsWidgets);
    expect(find.text('High alert'), findsOneWidget);
    expect(find.text('150'), findsWidgets);
    expect(find.text('Low alert'), findsOneWidget);
    expect(find.text('45'), findsWidgets);
    expect(find.text('Measuring'), findsOneWidget);
    expect(find.text('Continuous'), findsWidgets);
    expect(find.text('Alerts need Continuous or 1 min.'), findsOneWidget);
    expect(find.text('Save to strap'), findsOneWidget);
  });

  testWidgets('both alerts off shows Off and no heart alerts', (tester) async {
    final fixture = HrAlertsFixture(
      values: {interval: 0xfe, highKey: 0, lowKey: 0},
    );
    await _pump(tester, fixture);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('no heart alerts'), findsOneWidget);
  });

  testWidgets('a sparse interval shows the paused banner and hero', (
    tester,
  ) async {
    final fixture = HrAlertsFixture(
      values: {interval: 10, highKey: 150, lowKey: 45},
    );
    await _pump(tester, fixture);
    expect(find.text('Alerts paused'), findsOneWidget);
    expect(find.text('Needs Continuous or 1 min.'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('no buzz'), findsOneWidget);
    expect(find.text('10 min'), findsWidgets);
    expect(find.text('Heart rate still logs.'), findsOneWidget);
  });

  testWidgets('reading shows skeletons and the reading strap line', (
    tester,
  ) async {
    final fixture = HrAlertsFixture()..gate = Completer<void>();
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themeWithoutMaterial(
            TdMode.light,
            TdDayState.on,
            const StrapHrAlertsView(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('BAND \u00b7 BPM'), findsOneWidget);
    expect(find.text('Reading\u2026'), findsOneWidget);
    expect(find.text('Reading strap\u2026'), findsOneWidget);
    expect(find.text('Save to strap'), findsOneWidget);
    fixture.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('read failed shows the banner, missing rows and no answer', (
    tester,
  ) async {
    await _pump(tester, HrAlertsFixture()..silent = true);
    expect(find.text("Couldn't read strap"), findsOneWidget);
    expect(find.text('The strap did not answer.'), findsOneWidget);
    expect(find.text('Try again'), findsWidgets);
    expect(find.text('not read'), findsOneWidget);
    expect(find.text('Not read'), findsOneWidget);
    expect(find.text('no answer'), findsOneWidget);
  });

  testWidgets('strap offline shows the last read and dims the controls', (
    tester,
  ) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    fixture.band.drop();
    // load() stamps the read with the fixture clock; age it by two days.
    fixture.controller.lastReadAt.value = hrAlertsNow.subtract(
      const Duration(days: 2),
    );
    await tester.pumpAndSettle();
    expect(find.text('Strap disconnected'), findsOneWidget);
    expect(find.text('Showing last read \u00b7 2d ago'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('last read'), findsOneWidget);
    expect(find.text('Connect to change alerts.'), findsOneWidget);
  });

  testWidgets('saved shows the toast', (tester) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    await tester.tap(find.byIcon(TdIcons.minus).first);
    await tester.tap(find.text('Save to strap'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to strap'), findsOneWidget);
    expect(fixture.writes, ['05 08 01 00 01 02 10 8c']);
  });

  testWidgets('save failed shows the reason and retry sends again', (
    tester,
  ) async {
    final fixture = await _pump(tester, HrAlertsFixture()..refuses = true);
    await tester.tap(find.byIcon(TdIcons.minus).first);
    await tester.tap(find.text('Save to strap'));
    await tester.pumpAndSettle();
    expect(find.text('Retry save'), findsOneWidget);
    expect(find.text('The strap did not accept the change.'), findsOneWidget);

    fixture.refuses = false;
    await tester.tap(find.text('Retry save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to strap'), findsOneWidget);
    expect(fixture.writes, hasLength(2));
  });

  testWidgets('a value not confirmed shows what the strap holds', (
    tester,
  ) async {
    await _pump(
      tester,
      HrAlertsFixture(values: {interval: 0xfe, highKey: 140, lowKey: 45})
        ..ignored.add(highKey),
    );
    await tester.tap(find.byIcon(TdIcons.plus).first);
    await tester.tap(find.text('Save to strap'));
    await tester.pumpAndSettle();

    expect(find.text('150 sent, strap holds 140'), findsOneWidget);
    expect(find.text('45\u2013140'), findsOneWidget);
    expect(find.text('140'), findsOneWidget);
    expect(find.text('Retry save'), findsOneWidget);
  });

  testWidgets('the measuring sheet lists the strap choices', (tester) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    fixture.choices[interval] = [0x00, 0x01, 0x0f, 0xfe, 0xff];
    await tester.tap(find.text('Measuring'));
    await tester.pumpAndSettle();
    fixture.push();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Measuring'));
    await tester.pumpAndSettle();

    expect(find.text('MEASURING'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('MEASURING')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('1 min'), findsOneWidget);
    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('Automatic'), findsOneWidget);
    expect(find.text('5 min'), findsNothing);
    await tester.tap(find.text('15 min'));
    await tester.pumpAndSettle();
    expect(fixture.controller.measuring, 15);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('MEASURING'), findsNothing);
    expect(find.text('15 min'), findsOneWidget);
  });

  testWidgets('only reported settings are drawn', (tester) async {
    await _pump(tester, HrAlertsFixture(values: {lowKey: 45}));

    expect(find.text('Low alert'), findsOneWidget);
    expect(find.text('buzz below'), findsOneWidget);
    expect(find.text('High alert'), findsNothing);
    expect(find.text('Measuring'), findsNothing);
    expect(find.text('High stress'), findsNothing);
  });

  testWidgets('high stress writes at once and shows sending', (tester) async {
    final fixture = await _pump(
      tester,
      HrAlertsFixture(values: {highKey: 150, stressBuzzKey: 0}),
    );
    final toggle = find.byWidgetPredicate(
      (w) => w is TdToggle && w.label == 'High stress',
    );
    fixture.gate = Completer<void>();
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    expect(find.byIcon(TdIcons.loader), findsOneWidget);
    await tester.tap(toggle);
    fixture.gate!.complete();
    await tester.pumpAndSettle();

    expect(fixture.writes, ['05 08 01 00 01 14 0b 01']);
    expect(tester.widget<TdToggle>(toggle).value, isTrue);
  });

  for (final mode in TdMode.values) {
    testWidgets('the largest text size fits 360 dp, ${mode.name}', (
      tester,
    ) async {
      final fixture = await _pump(
        tester,
        HrAlertsFixture(
          values: {interval: 0xfe, highKey: 150, lowKey: 45, stressBuzzKey: 1},
        )..locked.add(highKey),
        mode: mode,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      fixture.controller.stepHigh(-1);
      unawaited(fixture.controller.save());
      await tester.pumpAndSettle();
      expect(
        find.text('The strap does not allow changing this.'),
        findsOneWidget,
      );
      fixture.controller.openInterval();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Back closes the interval sheet, not the page', (tester) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    fixture.controller.openInterval();
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(find.byType(StrapHrAlertsView), findsOneWidget);
  });

  testWidgets('toggles turn each alert off and on', (tester) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    final toggles = find.byType(TdToggle);
    // High, low and the irregular rhythm switch.
    expect(toggles, findsNWidgets(3));
    await tester.tap(toggles.first);
    await tester.pumpAndSettle();
    expect(fixture.controller.high, 0);
    await tester.tap(toggles.first);
    await tester.pumpAndSettle();
    expect(fixture.controller.high, 200);
  });

  group('irregular rhythm row', () {
    bool switchOn(WidgetTester tester) => tester
        .widget<TdToggle>(
          find.byWidgetPredicate(
            (w) => w is TdToggle && w.label == 'Irregular rhythm monitoring',
          ),
        )
        .value;

    testWidgets('off: the card sits under Measuring with the switch off', (
      tester,
    ) async {
      await _pump(tester, HrAlertsFixture());
      expect(find.text('Irregular rhythm monitoring'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Irregular rhythm monitoring')).dy,
        greaterThan(tester.getTopLeft(find.text('Measuring')).dy),
      );
      expect(switchOn(tester), isFalse);
      expect(find.byIcon(TdIcons.loader), findsNothing);
    });

    testWidgets('on: a tap writes, then the switch shows on', (tester) async {
      final fixture = await _pump(tester, HrAlertsFixture());
      await tester.ensureVisible(find.byType(TdToggle).last);
      await tester.tap(find.byType(TdToggle).last);
      await tester.pumpAndSettle();
      expect(fixture.afWrites, [true]);
      expect(switchOn(tester), isTrue);
    });

    testWidgets('sending: the loader shows and the switch ignores taps', (
      tester,
    ) async {
      final fixture = HrAlertsFixture()..afGate = Completer<void>();
      fixture.put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 760),
              disableAnimations: true,
            ),
            child: themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              const StrapHrAlertsView(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(TdToggle).last);
      await tester.tap(find.byType(TdToggle).last);
      await tester.pump();
      expect(find.byIcon(TdIcons.loader), findsOneWidget);
      await tester.tap(find.byType(TdToggle).last);
      await tester.pump();
      expect(fixture.afWrites, [true]);

      fixture.afGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byIcon(TdIcons.loader), findsNothing);
      expect(switchOn(tester), isTrue);
    });

    testWidgets('failed: the switch stays off and the toast shows', (
      tester,
    ) async {
      final fixture = HrAlertsFixture()..afAccepts = false;
      await _pump(tester, fixture);
      await tester.ensureVisible(find.byType(TdToggle).last);
      await tester.tap(find.byType(TdToggle).last);
      await tester.pumpAndSettle();
      expect(switchOn(tester), isFalse);
      expect(find.text("Strap didn't accept it"), findsOneWidget);
    });
  });
}
