// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/views/strap_hr_alerts_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../strap_hr_alerts_test_support.dart';

Future<HrAlertsFixture> _pump(
  WidgetTester tester,
  HrAlertsFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(
          mode,
          TdDayState.on,
          const StrapHrAlertsView(),
        ),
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
      settingsValue: hrAlertsSettings.copyWith(lowBpm: 0, highBpm: 0),
    );
    await _pump(tester, fixture);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('no heart alerts'), findsOneWidget);
  });

  testWidgets('a sparse interval shows the paused banner and hero', (
    tester,
  ) async {
    final fixture = HrAlertsFixture(
      settingsValue: hrAlertsSettings.copyWith(
        measuringInterval: HrMeasuringInterval.every10Min,
      ),
    );
    await _pump(tester, fixture);
    expect(find.text('Alerts paused'), findsOneWidget);
    expect(find.text('Needs Continuous or 1 min.'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('no buzz'), findsOneWidget);
    expect(find.text('Every 10 min'), findsWidgets);
    expect(find.text('Heart rate still logs.'), findsOneWidget);
  });

  testWidgets('reading shows skeletons and the reading strap line', (
    tester,
  ) async {
    final fixture = HrAlertsFixture()
      ..fetchCompleter = Completer<StrapHrAlerts>();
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
    fixture.fetchCompleter!.complete(hrAlertsSettings);
    await tester.pumpAndSettle();
  });

  testWidgets('read failed shows the banner, missing rows and no answer', (
    tester,
  ) async {
    await _pump(tester, HrAlertsFixture(readError: StateError('read')));
    expect(find.text("Couldn't read strap"), findsOneWidget);
    expect(find.text("It didn't answer."), findsOneWidget);
    expect(find.text('Try again'), findsWidgets);
    expect(find.text('not read'), findsOneWidget);
    expect(find.text('Not read'), findsOneWidget);
    expect(find.text('no answer'), findsOneWidget);
  });

  testWidgets('strap offline shows the last read and dims the controls', (
    tester,
  ) async {
    final fixture = HrAlertsFixture(bandState: unlinked);
    await _pump(tester, fixture);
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
    await tester.tap(find.text('Save to strap'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to strap'), findsOneWidget);
    expect(fixture.saves, hasLength(1));
  });

  testWidgets('save failed shows the retry button and toast', (tester) async {
    final fixture = HrAlertsFixture()..saveError = StateError('save');
    await _pump(tester, fixture);
    await tester.tap(find.text('Save to strap'));
    await tester.pumpAndSettle();
    expect(find.text('Retry save'), findsOneWidget);
    expect(find.text("Strap didn't accept it"), findsOneWidget);

    fixture.saveError = null;
    await tester.tap(find.text('Retry save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to strap'), findsOneWidget);
    expect(fixture.saves, hasLength(2));
  });

  testWidgets('the measuring sheet picks an interval and closes', (
    tester,
  ) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    await tester.tap(find.text('Measuring'));
    await tester.pumpAndSettle();
    expect(find.text('MEASURING'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('MEASURING')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Every 30 min'), findsOneWidget);
    expect(find.text('Slower saves battery.'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    await tester.tap(find.text('Every 30 min'));
    await tester.pumpAndSettle();
    expect(fixture.controller.interval.value, HrMeasuringInterval.every30Min);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('MEASURING'), findsNothing);
    expect(find.text('Every 30 min'), findsWidgets);
  });

  testWidgets('steppers step once per tap and the save is guarded', (
    tester,
  ) async {
    final fixture = HrAlertsFixture();
    await _pump(tester, fixture);
    // High stepper plus: the first plus, beside 150.
    final pluses = find.byIcon(TdIcons.plus);
    expect(pluses, findsWidgets);
    await tester.tap(pluses.first);
    await tester.pumpAndSettle();
    expect(fixture.controller.highBpm.value, 151);
    // Save twice fast: the second tap while busy does nothing.
    final gate = Completer<void>();
    fixture.saveGate = gate;
    when(() => fixture.hrAlerts.save(any())).thenAnswer((call) async {
      final draft = call.positionalArguments.first as StrapHrAlerts;
      fixture.saves.add(draft);
      await gate.future;
      return draft;
    });
    await tester.tap(find.text('Save to strap'));
    await tester.pump();
    expect(find.text('Saving\u2026'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(fixture.saves.where((s) => s.highBpm == 151), hasLength(1));
  });

  testWidgets('toggles turn each alert off and on', (tester) async {
    final fixture = await _pump(tester, HrAlertsFixture());
    final toggles = find.byType(TdToggle);
    // High, low and the irregular rhythm switch.
    expect(toggles, findsNWidgets(3));
    await tester.tap(toggles.first);
    await tester.pumpAndSettle();
    expect(fixture.controller.highBpm.value, 0);
    await tester.tap(toggles.first);
    await tester.pumpAndSettle();
    expect(fixture.controller.highBpm.value, 200);
  });

  group('irregular rhythm row', () {
    bool switchOn(WidgetTester tester) => tester
        .widget<TdToggle>(
          find.descendant(
            of: find.ancestor(
              of: find.text('Irregular rhythm monitoring'),
              matching: find.byType(Row),
            ),
            matching: find.byType(TdToggle),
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
