// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/recovery_contributors_view.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

Future<void> _pump(
  WidgetTester tester,
  RecoveryContributorsFixture fixture, {
  TdMode mode = TdMode.light,
  DateTime Function()? now,
  double width = 360,
  double scale = 1,
}) async {
  fixture.put(now: now);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: SizedBox.fromSize(
        size: Size(width, 760),
        child: themed(mode, TdDayState.on, const RecoveryContributorsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(NavTab.today);
  });
  tearDown(resetGetx);

  for (final width in const [320.0, 360.0, 412.0]) {
    testWidgets('each bar stands over its weekday at $width dp', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.nine(), width: width);
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      final bars = find.byType(AnimatedPositioned);
      expect(bars, findsNWidgets(7));
      for (final (index, day) in const [
        'Tu',
        'We',
        'Th',
        'Fr',
        'Sa',
        'Su',
        'Mo',
      ].indexed) {
        final bar = find.descendant(
          of: bars.at(index),
          matching: find.byType(DecoratedBox),
        );
        expect(
          tester.getCenter(bar).dx,
          closeTo(tester.getCenter(find.text(day)).dx, 0.6),
          reason: day,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a past day speaks of that night, never of last night', (
    tester,
  ) async {
    await _pump(
      tester,
      RecoveryContributorsFixture.nine(),
      now: () => DateTime.utc(2026, 12, 3, 12),
    );
    expect(find.text("Last night's sleep"), findsNothing);
    expect(find.text("Yesterday's Load"), findsNothing);
    expect(find.text("That night's sleep"), findsOneWidget);
    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();

    expect(find.text('HRV · THAT NIGHT'), findsOneWidget);
    expect(find.text('HRV · LAST NIGHT'), findsNothing);
  });

  testWidgets('the recent sleep mean is named a 7-night average', (
    tester,
  ) async {
    await _pump(tester, RecoveryContributorsFixture.nine());
    await tester.tap(find.text('Recent sleep'));
    await tester.pumpAndSettle();

    expect(find.textContaining('7-NIGHT AVERAGE'), findsOneWidget);
    expect(find.textContaining('LAST NIGHT'), findsNothing);
  });

  testWidgets('the arrow belongs to a helping effect only', (tester) async {
    await _pump(tester, RecoveryContributorsFixture.nine());
    await tester.tap(find.text('Skin temp'));
    await tester.pumpAndSettle();

    expect(find.text('In range'), findsOneWidget);
    expect(find.byIcon(TdIcons.arrowUp), findsNothing);
    expect(find.byIcon(TdIcons.trendingUp), findsNothing);
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: text at 1.6 fits a 320 dp phone', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.nine(),
        mode: mode,
        width: 320,
        scale: 1.6,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final mode in TdMode.values) {
    testWidgets('nine draws the score, verdict and every contributor', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.nine(), mode: mode);

      expect(find.text('Contributors'), findsOneWidget);
      expect(find.text('78'), findsOneWidget);
      expect(find.text('Push'), findsOneWidget);
      expect(find.text('9 of 9'), findsOneWidget);
      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('Better than usual'), findsNWidgets(4));
      expect(find.text('In range'), findsNWidgets(4));
      expect(find.text('A little off'), findsOneWidget);
      expect(find.text('52 ms'), findsOneWidget);
      expect(find.text('54 bpm'), findsOneWidget);
      expect(find.text('7h 46m'), findsOneWidget);
      expect(find.text('7h 12m'), findsOneWidget);
      expect(find.text('+0.1 \u00b0C'), findsOneWidget);
      expect(find.text('14.2 rpm'), findsOneWidget);
      expect(find.text('17.2'), findsOneWidget);
      expect(find.text('97%'), findsOneWidget);
      expect(find.text('23:34'), findsOneWidget);
      expect(find.byIcon(TdIcons.activity), findsOneWidget);
      expect(find.byIcon(TdIcons.arrowUpRight), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('some missing counts what is there and names the gaps', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.someMissing(),
        mode: mode,
      );

      expect(find.text('6 of 9'), findsOneWidget);
      expect(find.text('No reading'), findsNWidgets(2));
      expect(find.text('Learning \u00b7 3 of 7'), findsOneWidget);
      expect(find.text('9 of 9'), findsNothing);
      expect(find.text('52 ms'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row without a served state draws no caption', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.withoutEffect(),
        mode: mode,
      );

      expect(find.text('Better than usual'), findsNWidgets(3));
      expect(find.text('In range'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a contributor opens over its seven nights and usual band', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.nine(),
        mode: mode,
      );
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('HRV \u00b7 LAST NIGHT'), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.text('ms'), findsOneWidget);
      expect(find.text('Better than usual'), findsOneWidget);
      expect(find.text('LAST 7 NIGHTS'), findsOneWidget);
      expect(find.text('Usual 44\u201368 ms'), findsOneWidget);
      expect(find.text('Tu'), findsOneWidget);
      expect(find.text('Mo'), findsOneWidget);
      expect(find.text('Resting HR'), findsOneWidget);
      expect(find.text('54 bpm'), findsOneWidget);
      expect(find.text('Sleep'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a positive skin temp deviation prints signed, never absolute',
      (tester) async {
        await _pump(
          tester,
          RecoveryContributorsFixture.skinTemp(const [
            0.1,
            0.2,
            -0.1,
            0.1,
            0.3,
            0.0,
            0.26,
          ]),
          mode: mode,
        );

        expect(find.text('+0.3 \u00b0C'), findsOneWidget);
        expect(find.textContaining('34.'), findsNothing);

        await tester.tap(find.text('Skin temp'));
        await tester.pumpAndSettle();

        expect(find.text('+0.3'), findsOneWidget);
        expect(find.text('\u00b0C'), findsOneWidget);
        expect(find.text('Usual -0.3\u20130.4 \u00b0C'), findsOneWidget);
        expect(find.textContaining('34.'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('a negative skin temp deviation keeps its minus sign', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.skinTemp(const [
          0.1,
          0.2,
          -0.1,
          0.1,
          0.3,
          0.0,
          -0.42,
        ]),
        mode: mode,
      );

      expect(find.text('\u22120.4 \u00b0C'), findsOneWidget);

      await tester.tap(find.text('Skin temp'));
      await tester.pumpAndSettle();

      expect(find.text('\u22120.4'), findsOneWidget);
      expect(find.textContaining('34.'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing skin temp deviation has no reading to open', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.skinTemp(const [
          0.1,
          0.2,
          -0.1,
          0.1,
          0.3,
          0.0,
          null,
        ]),
        mode: mode,
      );

      expect(find.text('8 of 9'), findsOneWidget);
      expect(find.text('No reading'), findsOneWidget);
      expect(find.textContaining('34.'), findsNothing);

      await tester.tap(find.text('Skin temp'));
      await tester.pumpAndSettle();

      expect(find.text('Contributors'), findsOneWidget);
      expect(find.text('LAST 7 NIGHTS'), findsNothing);
    });

    testWidgets('skin temp nights grow from a zero line, gaps stay empty', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.skinTemp(const [
          0.2,
          -0.3,
          null,
          0.0,
          0.1,
          -0.1,
          0.26,
        ]),
        mode: mode,
      );
      await tester.tap(find.text('Skin temp'));
      await tester.pumpAndSettle();

      final td = Theme.of(
        tester.element(find.byType(RecoveryContributorsView)),
      ).extension<TdColors>()!;
      final zero = tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == td.line,
        ),
      );
      final bars = find.descendant(
        of: find.byType(AnimatedPositioned),
        matching: find.byType(DecoratedBox),
      );

      // Six bars: the third night is a gap. Positive nights end on the line,
      // negative ones start on it, and 0.0 keeps a stub above it.
      expect(bars, findsNWidgets(6));
      for (final above in [0, 2, 3, 5]) {
        expect(tester.getRect(bars.at(above)).bottom, closeTo(zero.top, 0.01));
      }
      for (final below in [1, 4]) {
        expect(tester.getRect(bars.at(below)).top, closeTo(zero.top, 0.01));
      }
      // The gap keeps its slot: the third bar stands over Friday.
      expect(
        tester.getCenter(bars.at(2)).dx,
        closeTo(tester.getCenter(find.text('Fr')).dx, 0.6),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the related rows open resting HR trends and the night', (
      tester,
    ) async {
      final shell = _MockShell();
      when(
        () => shell.open(
          any(),
          metric: any(named: 'metric'),
          dayKey: any(named: 'dayKey'),
        ),
      ).thenAnswer((_) async {});
      Get.put<ShellNavController>(shell);
      RecoveryContributorsFixture.nine().put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(mode, TdDayState.on),
          home: const RecoveryContributorsView(),
          getPages: [
            GetPage<void>(
              name: Routes.night(healthDayKey),
              page: () => const Text('night page'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Resting HR'));
      await tester.pumpAndSettle();
      verify(
        () => shell.open(NavTab.trends, metric: 'rhr', dayKey: healthDayKey),
      ).called(1);

      await tester.tap(find.text('Sleep'));
      await tester.pumpAndSettle();
      expect(find.text('night page'), findsOneWidget);
    });

    testWidgets('every detail hero prints the list text for its row', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.nine(), mode: mode);

      for (final (row, number, unit, effect) in [
        ("Last night's sleep", '7h 46m', '', 'Better than usual'),
        ('Heart settled', '23:34', '', 'Better than usual'),
        ('Blood oxygen', '97', '%', 'In range'),
        ('Skin temp', '+0.1', '\u00b0C', 'In range'),
      ]) {
        final listText = unit == '\u00b0C' ? '$number $unit' : '$number$unit';
        expect(find.text(listText), findsOneWidget, reason: row);
        expect(find.text(effect), findsWidgets, reason: row);

        await tester.tap(find.text(row));
        await tester.pumpAndSettle();

        expect(find.text(number), findsOneWidget, reason: row);
        if (unit.isNotEmpty) {
          expect(find.text(unit), findsOneWidget, reason: row);
        }
        expect(
          find.text('$number$unit'),
          unit.isEmpty ? findsOneWidget : findsNothing,
          reason: row,
        );
        expect(find.text(effect), findsOneWidget, reason: row);
        expect(tester.takeException(), isNull, reason: row);

        Get.find<RecoveryContributorsController>().closeDetail();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('an online server failure does not blame the connection', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.failed(), mode: mode);

      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text('check your connection'), findsNothing);
    });

    testWidgets('offline failure blames the connection', (tester) async {
      final fixture = RecoveryContributorsFixture.failed();
      fixture.connectivity.offline.value = true;
      await _pump(tester, fixture, mode: mode);

      expect(find.text('check your connection'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsNothing);
    });

    testWidgets('loading draws the two skeletons', (tester) async {
      await _pump(tester, RecoveryContributorsFixture.loading(), mode: mode);

      expect(find.text('Contributors'), findsOneWidget);
      expect(find.text('78'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed draws the banner, empty score and note', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.failed(), mode: mode);

      expect(find.text("Couldn't load"), findsOneWidget);
      expect(find.text('Contributors'), findsNWidgets(2));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('RECOVERY'), findsOneWidget);
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offline shows the saved copy and its time', (tester) async {
      await _pump(tester, RecoveryContributorsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
      expect(find.text('saved copy'), findsOneWidget);
      expect(find.text('78'), findsOneWidget);
      expect(find.text('9 of 9'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      // The banner says it is a saved copy; the numbers stay readable.
      expect(find.byType(Opacity), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed usual-band read hides the band but keeps the page', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.normalFail(), mode: mode);
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text('HRV \u00b7 LAST NIGHT'), findsOneWidget);
      expect(find.text('Normal 44\u201368'), findsNothing);
      expect(find.text('52'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('back from a contributor returns to the list', (tester) async {
    await _pump(tester, RecoveryContributorsFixture.nine());

    for (final back in <Future<void> Function()>[
      () => tester.tap(find.byIcon(TdIcons.chevronLeft)),
      () => tester.binding.handlePopRoute(),
    ]) {
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();
      expect(find.text('LAST 7 NIGHTS'), findsOneWidget);

      await back();
      await tester.pumpAndSettle();
      expect(find.text('LAST 7 NIGHTS'), findsNothing);
      expect(find.text('Resting HR'), findsOneWidget);
    }
  });
}
