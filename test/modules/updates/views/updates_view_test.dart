// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';
import 'package:heliolytics/modules/updates/views/updates_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../updates_view_support.dart';

Future<UpdatesViewFixture> _pump(
  WidgetTester tester,
  String stem, {
  TdMode mode = TdMode.light,
  double textScale = 1,
}) async {
  final fixture = UpdatesViewFixture.build(stem);
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(mode, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: const UpdatesView(),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

List<DotKind> _dotKinds(WidgetTester tester) => [
  for (final dot in tester.widgetList<TdDot>(find.byType(TdDot))) dot.kind,
];

/// The words each state must show.
const Map<String, List<String>> _words = {
  '00-up-to-date': ['v1.0.2', 'Up to date', 'Check now', 'All releases'],
  '01-available-release-notes': [
    'New',
    'You have v1.0.2 \u00b7 18 MB',
    "WHAT'S NEW",
    'v1.1.0 \u00b7 10 Dec 2026',
    'Sleep plan nudges',
    'Faster strap sync',
    '18 MB on mobile data',
    'Install \u00b7 18 MB',
    'Later',
  ],
  '02-downloading': ['62%', '11 / 18 MB', 'Cancel'],
  '03-installing': ['Installing', 'Download checked', 'Start again'],
  '04-failed-retry': [
    'File check failed',
    "Checksum didn't match",
    'Nothing was installed',
    '7 / 18 MB',
    'Try again',
    'Open release page',
  ],
  '05-checking': ['Checking\u2026', 'Asking for new versions'],
  '06-offline': ["Can't reach updates", 'Unchecked', 'Try again'],
  '07-waits-for-workout': [
    'A workout is recording',
    'Waits for your workout',
  ],
  '08-installs-not-allowed': [
    'Allow installs',
    '18 MB',
    'Android needs this so Heliolytics can install its own update.',
    'Open settings',
    'Later',
  ],
  '09-check-failed': [
    "Couldn't check",
    'GitHub is busy. Try again in an hour.',
  ],
  '10-unchecked': ['Not checked yet', 'Unchecked', 'Check now'],
  '11-no-apk': ['No download for this phone', 'Open release page', 'Later'],
  '12-signature-conflict': ["Can't update this copy", 'Open release page'],
};

void main() {
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    for (final stem in updatesViewStems) {
      testWidgets('$stem draws in ${mode.name}', (tester) async {
        await _pump(tester, stem, mode: mode);

        for (final word in _words[stem]!) {
          expect(find.text(word), findsOneWidget, reason: word);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final stem in updatesViewStems) {
    testWidgets('$stem fits 360 dp at twice the text size', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pump(tester, stem, textScale: 2);

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the strip follows the download', (tester) async {
    await _pump(tester, '02-downloading');

    final kinds = _dotKinds(tester);
    expect(kinds, hasLength(30));
    expect(kinds.where((kind) => kind == DotKind.good), hasLength(18));
    expect(kinds.where((kind) => kind == DotKind.pending), hasLength(1));
  });

  testWidgets('a signature conflict offers no retry', (tester) async {
    await _pump(tester, '12-signature-conflict');

    expect(find.text('Try again'), findsNothing);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Cancel stops the download and offers the install again', (
    tester,
  ) async {
    final fixture = await _pump(tester, '02-downloading');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(fixture.controller.pageState, UpdatesState.available);
    expect(fixture.updates.cancels, 1);
    expect(find.text('Install \u00b7 18 MB'), findsOneWidget);
  });

  testWidgets('Open settings asks, then downloads', (tester) async {
    final fixture = await _pump(tester, '08-installs-not-allowed');

    await tester.tap(find.text('Open settings'));
    await tester.pump();

    expect(fixture.updates.installs, 1);
    expect(fixture.controller.pageState, UpdatesState.downloading);
  });
}
