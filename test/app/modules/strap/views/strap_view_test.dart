// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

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

Future<StrapController> _pump(
  WidgetTester tester,
  StrapFixture fixture, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 810),
}) async {
  final controller = await fixture.putAndLoad();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const StrapView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

StrapFixture _connected() => StrapFixture(
  initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
  healthState: healthReady(reported: 85, choice: 85),
);

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('connected shows the level, sync and agreeing settings', (
      tester,
    ) async {
      await _pump(tester, _connected(), mode: mode);

      expect(find.text('Strap'), findsOneWidget);
      expect(find.text('HELIO ..A3F2'), findsOneWidget);
      expect(find.text('BATTERY'), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Synced 12m ago'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text('Upload'), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.text('All-day SpO2'), findsOneWidget);
      expect(find.text('Low SpO2 alert'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('Strap agrees \u00b7 85%'), findsOneWidget);
      expect(find.text('Read again'), findsOneWidget);
      expect(find.text('Find device'), findsOneWidget);
      expect(find.text('Sync details'), findsOneWidget);
      expect(find.text('Wake buzz'), findsOneWidget);
      expect(find.text('in range'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      expect(find.byIcon(TdIcons.chevronLeft), findsOneWidget);
      expect(find.byIcon(TdIcons.bluetooth), findsOneWidget);
      expect(find.byIcon(TdIcons.droplet), findsOneWidget);
      expect(find.byIcon(TdIcons.upload), findsOneWidget);
      expect(find.byIcon(TdIcons.search), findsOneWidget);
      expect(find.byIcon(TdIcons.rotateCw), findsOneWidget);
      expect(find.byIcon(TdIcons.zap), findsOneWidget);
      expect(find.byIcon(TdIcons.refreshCw), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text('90'), findsOneWidget);
      expect(find.byType(TdHandNote), findsOneWidget);
      final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
      expect(note.size, TdHandNoteSize.heading);
      expect(tester.widget<TdToggle>(find.byType(TdToggle)).value, isTrue);
    });

    testWidgets('ready to connect shows the saved level and an unread card', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: unlinked,
          initialBattery: 92,
          healthState: healthPhase(StrapHealthConfigPhase.idle),
        ),
        mode: mode,
        size: const Size(360, 810),
      );

      expect(find.text('Ready to connect'), findsOneWidget);
      expect(find.text('92'), findsOneWidget);
      expect(find.text('Never synced'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Settings not read yet'), findsOneWidget);
      expect(find.byIcon(TdIcons.info), findsOneWidget);
      expect(find.text('first sync?'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      expect(find.text('Sync progress'), findsOneWidget);
      expect(find.text('Strap disconnected'), findsNothing);
    });

    testWidgets('disconnected shows the banner, a dash and the cached card', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: unlinked,
          initialBattery: 84,
          initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(find.text('Strap disconnected'), findsOneWidget);
      expect(find.text('Out of range'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('\u2014'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Synced 2d ago'), findsOneWidget);
      expect(find.text('Reconnect'), findsOneWidget);
      expect(find.text('Strap agrees \u00b7 85%'), findsOneWidget);
      expect(find.text('out of range'), findsOneWidget);
      expect(find.text('Sync progress'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsNothing);
      expect(find.text('84'), findsNothing);
    });

    testWidgets('connecting dims the actions and names the busy state', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: const BandSessionSnapshot(
            linkState: BandLinkState.connecting,
          ),
          initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(find.text('Connecting'), findsNWidgets(2));
      expect(find.text('Synced 3h ago'), findsOneWidget);
      expect(find.text('finding strap'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      final buttons = tester
          .widgetList<TdButton>(find.byType(TdButton))
          .toList();
      expect(
        buttons
            .where((button) => button.disabled)
            .map((button) => button.label),
        containsAll(<String>['Connecting', 'Upload', 'Scan']),
      );
      expect(
        buttons
            .where((button) => !button.disabled)
            .map((button) => button.label),
        containsAll(<String>['Read again', 'Find device']),
      );
    });
  }

  testWidgets('the all-day toggle saves the flipped choice', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.byType(TdToggle));
    await tester.pump();

    verify(() => fixture.health.setAllDay(false)).called(1);
  });

  testWidgets('an untouched segment tap is ignored', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.text('85'));
    await tester.pump();

    verifyNever(() => fixture.health.setLowAlert(85));
  });

  testWidgets('the low-alert segment saves the tapped choice', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.text('90'));
    await tester.pump();

    verify(() => fixture.health.setLowAlert(90)).called(1);
  });

  testWidgets('read again asks the health service', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);
    clearInteractions(fixture.health);

    await tester.tap(find.text('Read again'));
    await tester.pump();

    verify(() => fixture.health.load()).called(1);
  });

  testWidgets('the reconnect action starts a sync', (tester) async {
    final fixture = StrapFixture(
      bandState: unlinked,
      initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      healthState: healthReady(reported: 85, choice: 85),
    );
    await _pump(tester, fixture, size: const Size(360, 800));
    clearInteractions(fixture.sync);

    await tester.tap(find.text('Reconnect'));
    await tester.pump();

    verify(() => fixture.sync.connect()).called(1);
  });
}
