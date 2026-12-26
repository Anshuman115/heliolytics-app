// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

StrapAlarm _alarm(int index, int hour, {bool enabled = true}) => StrapAlarm(
  index: index,
  hour: hour,
  minute: 30,
  repeatMask: strapAlarmEveryDay,
  flags: enabled ? strapAlarmFlagEnabled : 0,
);

StrapAlarmList _list(List<StrapAlarm> alarms) => StrapAlarmList(
  capabilities: const StrapAlarmCapabilities(
    version: 1,
    maxCount: 8,
    titles: false,
    workday: false,
    smartWake: true,
  ),
  alarms: alarms,
  readAt: strapNow,
);

Future<void> _pump(WidgetTester tester, StrapFixture fixture) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 1000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      initialRoute: '/',
      getPages: [
        GetPage<void>(name: '/', page: () => const StrapView()),
        for (final route in [
          Routes.strapBattery,
          Routes.strapWear,
          Routes.uploadQueue,
          Routes.manageStrap,
          Routes.strapAlarms,
          Routes.bandAlerts,
          Routes.strapHrAlerts,
          Routes.strapOffBody,
          Routes.strapActions,
          Routes.syncKinds,
          Routes.sleepWakeBuzz,
        ])
          GetPage<void>(name: route, page: () => Text('page $route')),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

StrapFixture _connected({StrapAlarmList? alarms}) {
  final fixture = StrapFixture(
    initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
    healthState: healthReady(reported: 85, choice: 85),
  );
  if (alarms != null) fixture.alarms.list.value = alarms;
  return fixture;
}

void main() {
  tearDown(resetGetx);

  testWidgets('every entry chip opens its page', (tester) async {
    await _pump(
      tester,
      _connected(alarms: _list([_alarm(0, 9), _alarm(1, 7)])),
    );
    final chips = {
      StrapCopy.batteryEntry: Routes.strapBattery,
      StrapCopy.wearEntry: Routes.strapWear,
      StrapCopy.queueEntry: Routes.uploadQueue,
      StrapCopy.manageEntry: Routes.manageStrap,
      'Alarms \u00b7 07:30 +1': Routes.strapAlarms,
      StrapCopy.phoneAlertsEntry: Routes.bandAlerts,
      StrapCopy.hrAlertsEntry: Routes.strapHrAlerts,
      StrapCopy.offBodyEntry: Routes.strapOffBody,
      StrapCopy.actionsEntry: Routes.strapActions,
      StrapCopy.syncDetailsEntry: Routes.syncKinds,
      StrapCopy.wakeBuzzEntry: Routes.sleepWakeBuzz,
    };
    for (final MapEntry(key: label, value: route) in chips.entries) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('page $route'), findsOneWidget, reason: label);
      Get.back<void>();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('every entry chip takes a finger-high touch of its own', (
    tester,
  ) async {
    await _pump(tester, _connected());
    final areas = [
      for (final label in [
        StrapCopy.batteryEntry,
        StrapCopy.wearEntry,
        StrapCopy.queueEntry,
        StrapCopy.manageEntry,
        StrapCopy.phoneAlertsEntry,
        StrapCopy.hrAlertsEntry,
        StrapCopy.offBodyEntry,
        StrapCopy.actionsEntry,
        StrapCopy.syncDetailsEntry,
        StrapCopy.wakeBuzzEntry,
      ])
        tester.getRect(
          find
              .ancestor(of: find.text(label), matching: find.byType(TdTap))
              .last,
        ),
    ];
    for (final area in areas) {
      expect(area.height, greaterThanOrEqualTo(48));
      expect(area.width, greaterThanOrEqualTo(48));
      for (final other in areas) {
        if (other != area) expect(area.overlaps(other), isFalse);
      }
    }
  });

  testWidgets('the chosen low alert is still a button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _connected());
    expect(
      tester.getSemantics(find.text(StrapCopy.thresholdChoice(85))),
      isSemantics(isButton: true, isSelected: true),
    );
    semantics.dispose();
  });

  testWidgets('quiet text on the dark card can be read', (tester) async {
    for (final (mode, state) in tdThemes) {
      final colors = TdColors.of(mode, state);
      final light = colors.dim.computeLuminance();
      final dark = colors.ink.computeLuminance();
      final (high, low) = light > dark ? (light, dark) : (dark, light);
      expect((high + 0.05) / (low + 0.05), greaterThanOrEqualTo(4.5));
    }
    await _pump(tester, _connected());
    for (final text in [StrapCopy.battery, StrapCopy.percent]) {
      expect(
        tester.widget<Text>(find.text(text)).style!.color,
        TdColors.lightOn.dim,
      );
    }
  });

  testWidgets('the alarms chip follows a list read on its own page', (
    tester,
  ) async {
    final fixture = _connected();
    await _pump(tester, fixture);
    expect(find.text('Alarms \u00b7 Not read yet'), findsOneWidget);

    fixture.alarms.list.value = _list([_alarm(0, 9)]);
    await tester.pump();

    expect(find.text('Alarms \u00b7 09:30'), findsOneWidget);
  });

  group('alarm summary', () {
    test('is the first enabled alarm by time and the count of the others', () {
      expect(
        StrapCopy.alarmsSummary(
          _list([_alarm(0, 9), _alarm(1, 6, enabled: false), _alarm(2, 7)]),
        ),
        'Alarms \u00b7 07:30 +1',
      );
      expect(
        StrapCopy.alarmsSummary(_list([_alarm(0, 9)])),
        'Alarms \u00b7 09:30',
      );
    });

    test('says Off with none enabled and Not read yet before a read', () {
      expect(
        StrapCopy.alarmsSummary(_list([_alarm(0, 9, enabled: false)])),
        'Alarms \u00b7 Off',
      );
      expect(StrapCopy.alarmsSummary(null), 'Alarms \u00b7 Not read yet');
    });
  });

  testWidgets('the Find failure line clears on the next Find tap', (
    tester,
  ) async {
    final fixture = _connected();
    await _pump(tester, fixture);
    fixture.findFailureRx.value = FindDeviceFailure.startFailed;
    await tester.pump();
    expect(find.text(StrapCopy.findStartFailed), findsOneWidget);

    await tester.tap(find.text(StrapCopy.findDevice));
    await tester.pumpAndSettle();

    expect(find.text(StrapCopy.findStartFailed), findsNothing);
  });

  testWidgets('the Find failure line clears when the page is entered again', (
    tester,
  ) async {
    final fixture = _connected();
    fixture.findFailureRx.value = FindDeviceFailure.startFailed;
    await _pump(tester, fixture);

    expect(find.text(StrapCopy.findStartFailed), findsNothing);
    expect(fixture.findFailureRx.value, isNull);
  });

  testWidgets('the SpO2 card is not read, with no selection, before a read', (
    tester,
  ) async {
    await _pump(
      tester,
      StrapFixture(
        bandState: unlinked,
        healthState: const StrapHealthConfigState(),
      ),
    );

    expect(find.byType(TdToggle), findsNothing);
    expect(find.text('85%'), findsNothing);
    expect(find.text(StrapCopy.settingsNotReadYet), findsOneWidget);
  });
}
