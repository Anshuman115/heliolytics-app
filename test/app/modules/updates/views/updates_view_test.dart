// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';
import 'package:heliolytics/app/modules/updates/views/updates_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../updates_test_support.dart';
import '../updates_view_support.dart';

Future<UpdatesViewFixture> _pump(
  WidgetTester tester,
  String stem, {
  TdMode mode = TdMode.light,
}) async {
  final fixture = UpdatesViewFixture.build(stem);
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(mode, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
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

void main() {
  setUpAll(() {
    registerFallbackValue(release());
    registerFallbackValue(capability());
  });

  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    final suffix = ' (${mode.name})';

    testWidgets('00 up to date draws the version and the switch$suffix', (
      tester,
    ) async {
      await _pump(tester, '00-up-to-date', mode: mode);

      expect(find.text('v1.0.2'), findsOneWidget);
      expect(find.text('Up to date'), findsOneWidget);
      expect(find.text('Checked just now'), findsOneWidget);
      expect(find.text('Check every day'), findsOneWidget);
      expect(find.text('Tells you about new versions'), findsOneWidget);
      expect(find.text("you're current"), findsOneWidget);
      expect(find.text('Check now'), findsOneWidget);
      expect(find.text('All releases'), findsOneWidget);
      expect(find.text('Release page'), findsOneWidget);
    });

    testWidgets('01 available draws the notes and the install button$suffix', (
      tester,
    ) async {
      await _pump(tester, '01-available-release-notes', mode: mode);

      expect(find.text('v1.1.0'), findsNWidgets(2));
      expect(find.text('New'), findsOneWidget);
      expect(find.text('You have v1.0.2 \u00b7 18 MB'), findsOneWidget);
      expect(find.text("WHAT'S NEW"), findsOneWidget);
      expect(find.text('Sleep plan nudges'), findsOneWidget);
      expect(find.text('Faster strap sync'), findsOneWidget);
      expect(find.text('Fixes and polish'), findsOneWidget);
      expect(find.text('Install \u00b7 18 MB'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
    });

    testWidgets('02 downloading draws the percent and the strip$suffix', (
      tester,
    ) async {
      await _pump(tester, '02-downloading', mode: mode);

      expect(find.text('62%'), findsOneWidget);
      expect(find.text('downloading'), findsOneWidget);
      expect(find.text('11 of 18 MB \u00b7 v1.1.0'), findsOneWidget);
      expect(find.text('DOWNLOADING'), findsOneWidget);
      expect(find.text('11 / 18 MB'), findsOneWidget);
      expect(find.text('checked after it lands'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      final kinds = _dotKinds(tester);
      expect(kinds, hasLength(30));
      expect(kinds.where((kind) => kind == DotKind.good), hasLength(18));
      expect(kinds.where((kind) => kind == DotKind.pending), hasLength(1));
      expect(kinds.where((kind) => kind == DotKind.empty), hasLength(11));
    });

    testWidgets('03 installing fills the strip and names the signer$suffix', (
      tester,
    ) async {
      await _pump(tester, '03-installing', mode: mode);

      expect(find.text('Installing'), findsOneWidget);
      expect(find.text('The app closes when done'), findsOneWidget);
      expect(find.text('INSTALLING'), findsOneWidget);
      expect(
        find.text('Verified \u00b7 signed by Heliolytics'),
        findsOneWidget,
      );
      expect(find.text('one moment'), findsOneWidget);
      expect(find.text('Installing\u2026'), findsOneWidget);

      final kinds = _dotKinds(tester);
      expect(kinds, hasLength(30));
      expect(kinds.every((kind) => kind == DotKind.good), isTrue);
    });

    testWidgets(
      '04 failed draws the banner, the reason and both actions$suffix',
      (tester) async {
        await _pump(tester, '04-failed-retry', mode: mode);

        expect(find.text('Download stopped'), findsOneWidget);
        expect(find.text("Checksum didn't match"), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('v1.1.0'), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Nothing was installed'), findsOneWidget);
        expect(find.text('STOPPED AT'), findsOneWidget);
        expect(find.text('7 / 18 MB'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.text('Open release page'), findsOneWidget);

        final kinds = _dotKinds(tester);
        expect(kinds, hasLength(30));
        expect(kinds.where((kind) => kind == DotKind.good), hasLength(11));
        expect(kinds.where((kind) => kind == DotKind.pending), hasLength(1));
      },
    );

    testWidgets('05 checking draws the low strip and the skeleton$suffix', (
      tester,
    ) async {
      await _pump(tester, '05-checking', mode: mode);

      expect(find.text('Checking\u2026'), findsOneWidget);
      expect(find.text('Asking for new versions'), findsOneWidget);
      expect(find.text('CHECKING'), findsOneWidget);
      expect(find.text('Check now'), findsOneWidget);

      final kinds = _dotKinds(tester);
      expect(kinds, hasLength(30));
      expect(kinds.every((kind) => kind == DotKind.low), isTrue);
    });

    testWidgets('06 offline draws the banner and the unchecked chip$suffix', (
      tester,
    ) async {
      await _pump(tester, '06-offline', mode: mode);

      expect(find.text("Can't reach updates"), findsOneWidget);
      expect(find.text('Last checked just now'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Unchecked'), findsOneWidget);
      expect(find.text('Checked just now'), findsOneWidget);
      expect(find.text('Check every day'), findsOneWidget);
      expect(find.text('All releases'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('07 waits for the workout and says so$suffix', (tester) async {
      await _pump(tester, '07-waits-for-workout', mode: mode);

      expect(find.text('v1.1.0'), findsNWidgets(2));
      expect(find.text('A workout is recording'), findsOneWidget);
      expect(find.text('after your run'), findsOneWidget);
      expect(find.text('Waits for your workout'), findsOneWidget);
    });

    testWidgets('08 not allowed asks for the install permission$suffix', (
      tester,
    ) async {
      await _pump(tester, '08-installs-not-allowed', mode: mode);

      expect(find.text('v1.1.0'), findsOneWidget);
      expect(find.text('18 MB \u00b7 ready to install'), findsOneWidget);
      expect(find.text('Allow installs'), findsOneWidget);
      expect(find.text('Android asks once'), findsOneWidget);
      expect(find.text('Open settings'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
    });
  }

  testWidgets('the daily switch stores the choice', (tester) async {
    final fixture = await _pump(tester, '00-up-to-date');
    expect(fixture.controller.daily, isTrue);

    await tester.tap(find.byType(TdToggle));
    await tester.pumpAndSettle();

    expect(fixture.controller.daily, isFalse);
  });

  testWidgets('Cancel stops the download and offers the install again', (
    tester,
  ) async {
    final fixture = await _pump(tester, '02-downloading');
    expect(fixture.controller.pageState, UpdatesState.downloading);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(fixture.controller.pageState, UpdatesState.available);
    expect(find.text('Install \u00b7 18 MB'), findsOneWidget);
  });
}
