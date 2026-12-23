// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/band_alerts/views/allowed_apps_view.dart';
import 'package:heliolytics/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/modules/band_alert_patterns/views/band_alert_patterns_view.dart';
import 'package:heliolytics/modules/band_alerts/views/band_alerts_view.dart';
import 'package:heliolytics/modules/phone_alert_options/bindings/phone_alert_options_binding.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';
import 'package:heliolytics/core/theme/td_theme.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../phone_alert_options/phone_alert_options_test_support.dart';
import '../band_alerts_test_support.dart';

const _whatsapp = 'com.whatsapp';
const _telegram = 'org.telegram.messenger';
const _slack = 'com.Slack';

Future<BandAlertsFixture> _pump(
  WidgetTester tester,
  BandAlertsFixture fixture, {
  bool apps = false,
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
        child: themed(
          mode,
          TdDayState.on,
          apps ? const AllowedAppsView() : const BandAlertsView(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(() async {
    registerPhoneAlertFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  group('Band alerts', () {
    testWidgets('a build outside debug draws the Phone alert options entry', (
      tester,
    ) async {
      debugSetRelease(true);
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(config: const BandAlertsConfig(enabled: true)),
        ),
      );

      expect(find.byIcon(TdIcons.bell), findsNothing);
      expect(find.byIcon(TdIcons.slidersHorizontal), findsOneWidget);
    });

    testWidgets('bootstrapping shows the reading skeleton', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(alerts: stateWith(isLoading: true)),
      );

      expect(find.text('loading'), findsNWidgets(2));
      expect(find.text('Reading switch and permissions'), findsOneWidget);
      expect(find.text('READING SETTINGS'), findsOneWidget);
      expect(find.text('One moment.'), findsOneWidget);
      expect(find.text('Waiting for settings'), findsOneWidget);
      expect(find.text('SETUP'), findsNothing);
    });

    testWidgets('off with two gates closed asks for setup', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram},
            ),
            readiness: const BandAlertsReadiness(phoneStateGranted: true),
          ),
        ),
      );

      expect(find.text('Off'), findsOneWidget);
      expect(find.text('setup'), findsOneWidget);
      expect(find.text('Two steps before alerts can start'), findsOneWidget);
      expect(find.text('2 / 4'), findsOneWidget);
      expect(find.text('Notification access'), findsOneWidget);
      expect(find.text('Phone permission'), findsOneWidget);
      expect(find.text('Notification permission'), findsOneWidget);
      expect(find.text('At least one app'), findsOneWidget);
      expect(find.text('Fix'), findsNWidgets(2));
      expect(find.text('Grant permissions'), findsOneWidget);
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('Forward calls'), findsOneWidget);
      expect(find.text('Call pattern'), findsOneWidget);
      expect(find.text('300/200/600/2000'), findsOneWidget);
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('two taps left'), findsOneWidget);
    });

    testWidgets('off ready shows every gate granted', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram},
            ),
          ),
        ),
      );

      expect(find.text('ready'), findsOneWidget);
      expect(find.text('Ready to listen, switch still off'), findsOneWidget);
      expect(find.text('Flip to start forwarding'), findsOneWidget);
      expect(find.text('4 / 4'), findsOneWidget);
      expect(find.text('Everything granted'), findsOneWidget);
      expect(find.text('No buzzes yet'), findsOneWidget);
      expect(find.text('flip it'), findsOneWidget);
      // The ready checklist still names the forwarding rule in OpenPencil words.
      expect(find.text('At least one app'), findsOneWidget);
    });

    testWidgets('on and forwarding is live', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              enabled: true,
              allowedPackages: {_whatsapp, _telegram},
            ),
            runtime: BandAlertsRuntime.forwarding,
          ),
        ),
      );

      expect(find.text('Live'), findsOneWidget);
      expect(find.text('listening'), findsOneWidget);
      expect(find.text('Ready, listening, 2 apps'), findsOneWidget);
      expect(find.text('Master switch'), findsOneWidget);
      expect(find.text('on air'), findsOneWidget);
    });

    testWidgets('on connecting shows the linking card', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              enabled: true,
              allowedPackages: {_whatsapp, _telegram},
            ),
            runtime: BandAlertsRuntime.waitingForStrap,
          ),
          link: const BandSessionSnapshot(linkState: BandLinkState.connecting),
        ),
      );

      expect(find.text('Link'), findsOneWidget);
      expect(find.text('connecting'), findsOneWidget);
      expect(find.text('Handshake with Helio strap'), findsOneWidget);
      expect(find.text('LINKING STRAP'), findsOneWidget);
      expect(find.text('Opening session.'), findsOneWidget);
      expect(find.text('Queued until ready'), findsOneWidget);
      expect(find.text('hold still'), findsOneWidget);
    });

    testWidgets('disconnected shows the problem banner', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              enabled: true,
              allowedPackages: {_whatsapp, _telegram},
            ),
            runtime: BandAlertsRuntime.waitingForStrap,
          ),
        ),
      );

      expect(find.text('Strap out of reach'), findsOneWidget);
      expect(find.text('Reconnect'), findsOneWidget);
      expect(find.text('Lost'), findsOneWidget);
      expect(find.text('offline'), findsOneWidget);
      expect(find.text('Toggle off and on to recover'), findsOneWidget);
      expect(find.text('Still switched on'), findsOneWidget);
      expect(find.text('reset the switch'), findsOneWidget);
    });

    testWidgets('enable blocked shows the toast and the fix', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram, _slack},
            ),
            readiness: oneGateMissing,
          ),
        ),
      );

      expect(find.text('blocked'), findsOneWidget);
      expect(find.text('One gate still closed'), findsOneWidget);
      expect(find.text('3 / 4'), findsOneWidget);
      expect(find.text('Fix'), findsOneWidget);
      expect(find.text('Grant permission'), findsOneWidget);
      expect(find.text('3 selected'), findsOneWidget);
      expect(find.text('permission first'), findsOneWidget);
      expect(find.text('Finish setup first'), findsOneWidget);
    });

    testWidgets('the blocked toast text has a Material ancestor', (
      tester,
    ) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(allowedPackages: {_whatsapp}),
            readiness: oneGateMissing,
          ),
        ),
      );

      final nearest = find.ancestor(
        of: find.text('Finish setup first'),
        matching: find.byType(Material),
      );
      expect(nearest, findsWidgets);
      expect(
        tester.widget<Material>(nearest.first).type,
        MaterialType.transparency,
      );
    });

    testWidgets('calls only names the calls chip', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(enabled: true, callsOnly: true),
            runtime: BandAlertsRuntime.forwarding,
          ),
        ),
      );

      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('calls only'), findsOneWidget);
      expect(find.text('Ringing forwards, apps muted'), findsOneWidget);
      // OpenPencil 07 draws four setup rows and no Everything granted line.
      expect(find.text('4 / 4'), findsOneWidget);
      expect(find.text('Notification access'), findsOneWidget);
      expect(find.text('Phone permission'), findsOneWidget);
      expect(find.text('Notification permission'), findsOneWidget);
      expect(find.text('Calls only selected'), findsOneWidget);
      expect(find.text('Everything granted'), findsNothing);
      expect(find.text('None'), findsOneWidget);
      expect(find.text('No app can buzz'), findsOneWidget);
      expect(find.text('just calls'), findsOneWidget);
    });

    testWidgets('forward off with no apps has no target', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(forwardCalls: false),
          ),
        ),
      );

      expect(find.text('no targets'), findsOneWidget);
      expect(find.text('Nothing to forward'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Notification permission'), findsOneWidget);
      expect(find.text('At least one app'), findsOneWidget);
      expect(find.text('Pick an app'), findsOneWidget);
      expect(find.text('pick a target'), findsOneWidget);
      expect(find.text('Call pattern'), findsNothing);
      expect(find.text('Calls and apps are both off'), findsNothing);
    });

    testWidgets('the master switch calls setEnabled once while busy', (
      tester,
    ) async {
      final fixture = await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram},
            ),
          ),
        ),
      );
      fixture.enabledCall = Completer<bool>();

      // The switch sits under the hero; tap its right end.
      final toggle = find.byWidgetPredicate(
        (w) => w.toString().contains('TdToggle'),
      );
      await tester.tap(toggle.first);
      await tester.pump();
      await tester.tap(toggle.first);
      await tester.pump();

      expect(fixture.setEnabledCalls, 1);
      fixture.enabledCall.complete(true);
      await tester.pumpAndSettle();
    });

    testWidgets('grant permissions calls requestPermissions once', (
      tester,
    ) async {
      final fixture = await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(callsOnly: true),
            readiness: noGates,
          ),
        ),
      );
      fixture.permissionsGate = Completer<void>();

      await tester.tap(find.text('Grant permissions'));
      await tester.pump();
      await tester.tap(find.text('Grant permissions'));
      await tester.pump();

      verify(() => fixture.alerts.requestPermissions()).called(1);
    });

    testWidgets('the sliders button opens Phone alert options', (tester) async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(enabled: true)),
      );
      fixture.put();
      PhoneAlertFixture().putServicesOnly();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final optionsPage = AppPages.pages.firstWhere(
        (p) => p.name == Routes.phoneAlertOptions,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const BandAlertsView()),
          ),
          getPages: [
            GetPage<void>(
              name: Routes.phoneAlertOptions,
              page: optionsPage.page,
              binding: PhoneAlertOptionsBinding(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(TdIcons.slidersHorizontal));
      await tester.pumpAndSettle();

      expect(find.text('Alert options'), findsOneWidget);
    });

    testWidgets('the Allowed apps card opens Allowed apps', (tester) async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            allowedPackages: {_whatsapp, _telegram},
          ),
        ),
      );
      fixture.put();
      fixture.putServicesOnly();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final appsPage = AppPages.pages.firstWhere(
        (p) => p.name == Routes.allowedApps,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const BandAlertsView()),
          ),
          getPages: [
            GetPage<void>(name: Routes.allowedApps, page: appsPage.page),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Allowed apps').last);
      await tester.pumpAndSettle();

      expect(find.byType(AllowedAppsView), findsOneWidget);
    });

    testWidgets('the Call pattern row opens the Call pattern page', (
      tester,
    ) async {
      final fixture = BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(allowedPackages: {_whatsapp}),
        ),
      );
      fixture.put();
      fixture.putServicesOnly();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final patternPage = AppPages.pages.firstWhere(
        (p) => p.name == Routes.bandAlertCallPattern,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const BandAlertsView()),
          ),
          getPages: [
            GetPage<void>(
              name: Routes.bandAlertCallPattern,
              page: patternPage.page,
              binding: patternPage.binding,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Call pattern'));
      await tester.pumpAndSettle();

      expect(find.byType(BandAlertPatternsView), findsOneWidget);
      expect(find.text('Calls'), findsOneWidget);
      expect(Get.find<BandAlertPatternsController>().slot, PatternSlot.call);
    });

    testWidgets('reconnect calls retry once while busy', (tester) async {
      final fixture = await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              enabled: true,
              allowedPackages: {_whatsapp, _telegram},
            ),
            runtime: BandAlertsRuntime.waitingForStrap,
          ),
        ),
      );
      fixture.retryGate = Completer<void>();

      await tester.tap(find.text('Reconnect'));
      await tester.pump();
      await tester.tap(find.text('Reconnect'));
      await tester.pump();

      verify(() => fixture.alerts.retry()).called(1);
    });
  });

  group('Allowed apps', () {
    testWidgets('none selected', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(forwardCalls: false),
          ),
        ),
        apps: true,
      );

      expect(find.text('0'), findsOneWidget);
      expect(find.text('/ 8 apps'), findsOneWidget);
      expect(find.text('Only chosen apps can buzz'), findsOneWidget);
      expect(find.text('SUGGESTED'), findsOneWidget);
      expect(find.text('0/8'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('nothing chosen yet'), findsOneWidget);
    });

    testWidgets('some selected names them in the subtitle', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram, _slack},
            ),
          ),
        ),
        apps: true,
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('WhatsApp, Telegram, Slack'), findsOneWidget);
      expect(find.text('3/8'), findsOneWidget);
      expect(find.text('tap waves to tune'), findsOneWidget);
    });

    testWidgets('all eight selected', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: BandAlertsConfig(
              allowedPackages: bandAlertsSuggestedApps.keys.toSet(),
            ),
          ),
        ),
        apps: true,
      );

      expect(find.text('8'), findsOneWidget);
      expect(find.text('Every suggested app can buzz'), findsOneWidget);
      expect(find.text('8/8'), findsOneWidget);
      expect(find.text('all buzz'), findsOneWidget);
    });

    testWidgets('tapping a row toggles that package once', (tester) async {
      final fixture = await _pump(tester, BandAlertsFixture(), apps: true);
      fixture.toggleGate = Completer<void>();

      await tester.tap(find.text('WhatsApp'));
      await tester.pump();
      await tester.tap(find.text('WhatsApp'));
      await tester.pump();

      verify(() => fixture.alerts.togglePackage(_whatsapp, true)).called(1);
    });

    testWidgets('tapping a wave opens that app pattern page', (tester) async {
      final fixture = BandAlertsFixture();
      fixture.put();
      fixture.putServicesOnly();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final patternPage = AppPages.pages.firstWhere(
        (p) => p.name == Routes.bandAlertAppPattern,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const AllowedAppsView()),
          ),
          getPages: [
            GetPage<void>(
              name: Routes.bandAlertAppPattern,
              page: patternPage.page,
              binding: patternPage.binding,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(TdIcons.audioWaveform).first);
      await tester.pumpAndSettle();

      expect(find.byType(BandAlertPatternsView), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      final controller = Get.find<BandAlertPatternsController>();
      expect(controller.packageId, _whatsapp);
      expect(controller.packageLabel, 'WhatsApp');
    });

    testWidgets('dark mode draws the same page', (tester) async {
      await _pump(
        tester,
        BandAlertsFixture(
          alerts: stateWith(
            config: const BandAlertsConfig(
              allowedPackages: {_whatsapp, _telegram},
            ),
            runtime: BandAlertsRuntime.forwarding,
          ),
        ),
        apps: true,
        mode: TdMode.dark,
      );

      expect(find.text('Allowed apps'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });
  });

  testWidgets('Fix asks for the missing permission', (tester) async {
    final fixture = await _pump(
      tester,
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(callsOnly: true),
          readiness: noGates,
        ),
      ),
    );

    await tester.tap(find.text('Fix').first);
    await tester.pump();

    verify(() => fixture.alerts.requestPermissions()).called(1);
  });

  testWidgets('alerts paused for a sync are not called lost', (tester) async {
    await _pump(
      tester,
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(enabled: true),
          runtime: BandAlertsRuntime.busy,
        ),
      ),
    );

    expect(find.text('Paused'), findsWidgets);
    expect(find.text('Resumes when the strap is free'), findsOneWidget);
    expect(find.text('Strap out of reach'), findsNothing);
  });
}
