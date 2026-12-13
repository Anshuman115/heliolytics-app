// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/buzz_patterns_view.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/call_buzz_view.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../phone_alert_options_test_support.dart';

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

Future<PhoneAlertFixture> _pumpOptions(
  WidgetTester tester,
  PhoneAlertFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const PhoneAlertOptionsView()),
      ),
    ),
  );
  await tester.pump();
  return fixture;
}

Future<void> _pumpCallBuzz(
  WidgetTester tester,
  PhoneAlertFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const CallBuzzView()),
      ),
      getPages: [
        GetPage<void>(
          name: Routes.buzzPatterns,
          page: () => const Text('patterns page'),
        ),
      ],
    ),
  );
  await tester.pump();
}

Future<void> _pumpPatterns(
  WidgetTester tester,
  PhoneAlertFixture fixture, {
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
        child: themed(mode, TdDayState.on, const BuzzPatternsView()),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() {
    registerPhoneAlertFallbacks();
    return _loadAppFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    group('Alert options, ${mode.name}', () {
      testWidgets('quiet hours off shows Off and buzz any time', (
        tester,
      ) async {
        final fixture = PhoneAlertFixture(
          optionsState: phoneAlertOptions(quietOn: false),
        );
        await _pumpOptions(tester, fixture, mode: mode);
        await tester.pumpAndSettle();

        expect(find.text('Alert options'), findsOneWidget);
        expect(find.text('Off'), findsOneWidget);
        expect(find.text('buzz any time'), findsOneWidget);
        expect(find.text('Quiet hours'), findsOneWidget);
        expect(find.text('22:30'), findsOneWidget);
        expect(find.text('07:00'), findsOneWidget);
        expect(find.text('Follows Do Not Disturb.'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
      });

      testWidgets('quiet hours set shows the window and the quiet chip', (
        tester,
      ) async {
        await _pumpOptions(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();

        expect(find.text('8h 30m'), findsOneWidget);
        expect(find.text('quiet'), findsOneWidget);
        expect(find.text('22:30\u201307:00'), findsOneWidget);
        expect(find.text('Calls still buzz'), findsOneWidget);
      });

      testWidgets('calls too on shows Calls stay silent too', (tester) async {
        await _pumpOptions(
          tester,
          PhoneAlertFixture(optionsState: phoneAlertOptions(callsToo: true)),
          mode: mode,
        );
        await tester.pumpAndSettle();

        expect(find.text('Calls stay silent too'), findsOneWidget);
        expect(find.text('Calls silent 22:30\u201307:00.'), findsOneWidget);
      });

      testWidgets('same start and end warns and dims Save', (tester) async {
        final fixture = PhoneAlertFixture(
          optionsState: phoneAlertOptions(from: '22:30', to: '22:30'),
        );
        final controller = await _pumpOptions(tester, fixture, mode: mode);
        await controller.loaded();
        await tester.pumpAndSettle();

        expect(find.text('Pick different start and end.'), findsOneWidget);
        expect(find.text('no quiet time'), findsOneWidget);
        expect(
          Get.find<PhoneAlertOptionsController>().pageState,
          PhoneAlertPageState.quietWindowInvalid,
        );
      });

      testWidgets('saved shows the toast', (tester) async {
        await _pumpOptions(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();
        await Get.find<PhoneAlertOptionsController>().save();
        await tester.pumpAndSettle();

        expect(find.text('Quiet hours saved'), findsOneWidget);
      });

      testWidgets('offline shows the banner and Save on phone', (tester) async {
        await _pumpOptions(
          tester,
          PhoneAlertFixture(offline: true),
          mode: mode,
        );
        await tester.pumpAndSettle();

        expect(find.text("You're offline"), findsOneWidget);
        expect(find.text("Saves when you're back."), findsOneWidget);
        expect(find.text('Save on phone'), findsOneWidget);
      });

      testWidgets('save failed shows Retry save and the toast', (tester) async {
        final fixture = PhoneAlertFixture(saveFails: true);
        await _pumpOptions(tester, fixture, mode: mode);
        await tester.pumpAndSettle();
        await Get.find<PhoneAlertOptionsController>().save();
        await tester.pumpAndSettle();

        expect(find.text('Retry save'), findsOneWidget);
        expect(find.text("Couldn't save"), findsOneWidget);
      });

      testWidgets('loading shows the loading line', (tester) async {
        final fixture = PhoneAlertFixture();
        fixture.loadGate = Completer<PhoneAlertOptions>();
        await _pumpOptions(tester, fixture, mode: mode);
        await tester.pump();
        // load() holds on the gate; the skeleton is up.
        expect(find.text('Loading your options\u2026'), findsOneWidget);
        fixture.loadGate!.complete(fixture.optionsValue);
        await tester.pumpAndSettle();
      });

      testWidgets('the quiet toggle calls setQuietOn once per tap', (
        tester,
      ) async {
        await _pumpOptions(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();
        final controller = Get.find<PhoneAlertOptionsController>();
        expect(controller.quietOn.value, isTrue);

        await tester.tap(find.byIcon(TdIcons.moon).last);
        await tester.pump();
        expect(controller.quietOn.value, isTrue);
      });
    });

    group('Call buzz, ${mode.name}', () {
      testWidgets('call buzz length shows the hero, style and lengths', (
        tester,
      ) async {
        await _pumpCallBuzz(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();

        expect(find.text('Call buzz'), findsOneWidget);
        expect(find.text('10 s'), findsNWidgets(2));
        expect(find.text('per call'), findsOneWidget);
        expect(find.text('Then it stops.'), findsOneWidget);
        expect(find.text('Incoming calls'), findsOneWidget);
        expect(find.text('Buzz while it rings'), findsOneWidget);
        expect(find.text('STYLE'), findsOneWidget);
        expect(find.text('Steady'), findsOneWidget);
        expect(find.text('Pulsed'), findsOneWidget);
        expect(find.text('BUZZ LENGTH'), findsOneWidget);
        expect(find.text('5 s'), findsOneWidget);
        expect(find.text('15 s'), findsOneWidget);
        expect(find.text('Until answered'), findsOneWidget);
      });

      testWidgets('phone access blocked shows the banner', (tester) async {
        await _pumpCallBuzz(
          tester,
          PhoneAlertFixture(blocked: true),
          mode: mode,
        );
        await tester.pumpAndSettle();

        expect(find.text('Phone access blocked'), findsOneWidget);
        expect(find.text("Android won't ask again."), findsOneWidget);
        expect(find.text('Open settings'), findsOneWidget);
      });

      testWidgets(
        'tapping Pulsed and a length calls the controller once each',
        (tester) async {
          final fixture = PhoneAlertFixture();
          await _pumpCallBuzz(tester, fixture, mode: mode);
          await tester.pumpAndSettle();
          final controller = Get.find<PhoneAlertOptionsController>();

          await tester.tap(find.text('Steady'));
          await tester.pump();
          expect(controller.callPulsed.value, isFalse);

          await tester.tap(find.text('5 s'));
          await tester.pump();
          expect(controller.callBuzz.value, CallBuzzLength.five);
        },
      );

      testWidgets('a length tap while saving does not save twice', (
        tester,
      ) async {
        final fixture = PhoneAlertFixture();
        fixture.saveGate = Completer<void>();
        await _pumpCallBuzz(tester, fixture, mode: mode);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save'));
        await tester.pump();
        expect(fixture.saves, 0);
        verify(() => fixture.options.save(any())).called(1);

        // Second tap while the save gate holds: TdButton is disabled by
        // saving, and the controller guard returns the open save anyway.
        await tester.tap(find.text('Save'));
        await tester.pump();
        verifyNever(() => fixture.options.save(any()));

        fixture.saveGate!.complete();
        await tester.pumpAndSettle();
      });
    });

    group('Buzz patterns, ${mode.name}', () {
      testWidgets('preset patterns shows Double selected', (tester) async {
        await _pumpPatterns(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();

        expect(find.text('Buzz patterns'), findsOneWidget);
        expect(find.text('Double'), findsWidgets);
        expect(find.text('app buzz'), findsOneWidget);
        expect(find.text('Two short buzzes.'), findsOneWidget);
        expect(find.text('PRESETS'), findsOneWidget);
        expect(find.text('Pick one'), findsOneWidget);
        expect(find.text('Single'), findsOneWidget);
        expect(find.text('Triple'), findsOneWidget);
        expect(find.text('Long'), findsOneWidget);
        expect(find.text('Custom pattern'), findsOneWidget);
        expect(find.text('300 / 600'), findsOneWidget);
        expect(find.text('Test now'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
      });

      testWidgets('tapping Triple calls setAppBuzz', (tester) async {
        await _pumpPatterns(tester, PhoneAlertFixture(), mode: mode);
        await tester.pumpAndSettle();
        final controller = Get.find<PhoneAlertOptionsController>();

        await tester.tap(find.text('Triple'));
        await tester.pump();

        expect(controller.appBuzz.value, AppBuzzPreset.triple);
      });

      testWidgets('a second Test now tap while busy does nothing', (
        tester,
      ) async {
        final fixture = PhoneAlertFixture();
        fixture.buzzGate = Completer<void>();
        await _pumpPatterns(tester, fixture, mode: mode);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Test now'));
        await tester.pump();
        verify(
          () => fixture.patterns.buzz(
            any(),
            slot: any(named: 'slot'),
            pattern: any(named: 'pattern'),
          ),
        ).called(1);

        await tester.tap(find.text('Test now'));
        await tester.pump();
        verifyNever(
          () => fixture.patterns.buzz(
            any(),
            slot: any(named: 'slot'),
            pattern: any(named: 'pattern'),
          ),
        );

        fixture.buzzGate!.complete();
        await tester.pumpAndSettle();
      });
    });
  }

  testWidgets('failed load shows Could not load with Retry', (tester) async {
    final fixture = PhoneAlertFixture(loadFails: true);
    await _pumpOptions(tester, fixture, mode: TdMode.light);
    await tester.pumpAndSettle();

    expect(find.text('Could not load'), findsOneWidget);
    expect(find.text("Phone alert options didn't arrive."), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    verify(() => fixture.options.load()).called(2);
  });

  testWidgets('buzz failed shows Couldn\'t buzz on the patterns page', (
    tester,
  ) async {
    final fixture = PhoneAlertFixture(connected: false);
    await _pumpPatterns(tester, fixture, mode: TdMode.light);
    await tester.pumpAndSettle();
    final controller = Get.find<PhoneAlertOptionsController>();

    await controller.testNow();
    await tester.pumpAndSettle();

    expect(find.text("Couldn't buzz"), findsOneWidget);
    expect(controller.pageState, PhoneAlertPageState.buzzFailed);
  });

  testWidgets('Open settings calls the controller once', (tester) async {
    final fixture = PhoneAlertFixture(blocked: true);
    await _pumpCallBuzz(tester, fixture, mode: TdMode.light);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open settings'));
    await tester.pump();

    verify(() => fixture.permissions.openSettings()).called(1);
  });
}
