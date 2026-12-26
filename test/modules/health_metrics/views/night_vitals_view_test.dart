// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/night_vitals.dart';
import 'package:heliolytics/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/night_vitals_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  NightVitalsFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  await _pumpView(tester, mode);
}

Future<void> _pumpView(
  WidgetTester tester,
  TdMode mode, {
  Size size = const Size(360, 760),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const NightVitalsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final DateTime _evening = DateTime.utc(2026, 11, 29, 17, 28);

NightVitalsPoint _point(int minutes, double value) => NightVitalsPoint(
  ts: _evening.add(Duration(minutes: minutes)),
  value: value,
);

/// 22:58 to 06:44 with a low at 02:15, and [hr] and [breath] as given.
NightVitals _night({
  List<NightVitalsPoint> hr = const [],
  List<NightVitalsPoint> breath = const [],
}) => NightVitals(
  dayKey: healthDayKey,
  sleepStart: _evening,
  sleepEnd: _evening.add(const Duration(minutes: 466)),
  hrMin: hr.isEmpty ? null : 47,
  hrMinAt: hr.isEmpty ? null : _evening.add(const Duration(minutes: 197)),
  hrAvgAsleep: hr.isEmpty ? null : 57,
  hrv: 52,
  hrSeries: hr,
  breathSeries: breath,
);

/// The picture [chart] paints on its own.
Future<ui.Image> _paint(WidgetTester tester, Finder chart) async {
  final paint = tester.widget<CustomPaint>(chart);
  final size = tester.getSize(chart);
  final recorder = ui.PictureRecorder();
  paint.painter!.paint(Canvas(recorder), size);
  return recorder.endRecording().toImageSync(
    size.width.round(),
    size.height.round(),
  );
}

/// The columns of [chart] that hold any paint.
Future<Set<int>> _inkedColumns(WidgetTester tester, Finder chart) async {
  final columns = <int>{};
  await tester.runAsync(() async {
    final image = await _paint(tester, chart);
    final data = (await image.toByteData())!;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (data.getUint8((y * image.width + x) * 4 + 3) > 40) columns.add(x);
      }
    }
    image.dispose();
  });
  return columns;
}

/// The two night charts, heart rate first.
Finder _charts() => find.byWidgetPredicate(
  (widget) =>
      widget is CustomPaint &&
      widget.painter.runtimeType.toString() == '_ChartPainter',
);

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('lines draws the low, the two traces and three signals', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.lines(), mode: mode);

      expect(find.text('Night vitals'), findsOneWidget);
      expect(find.text('LOWEST HEART RATE'), findsOneWidget);
      expect(find.text('47'), findsOneWidget);
      expect(find.text('bpm'), findsOneWidget);
      expect(find.text('Avg 54 asleep'), findsOneWidget);
      expect(find.text('Lowest at 03:40'), findsOneWidget);
      expect(find.text('settled early'), findsOneWidget);
      expect(find.text('OVER THE NIGHT'), findsOneWidget);
      expect(find.text('22:58\u201306:44'), findsOneWidget);
      expect(find.text('Heart rate \u00b7 bpm'), findsOneWidget);
      expect(find.text('Breathing \u00b7 rpm'), findsOneWidget);
      expect(find.text('22:58'), findsOneWidget);
      expect(find.text('06:44'), findsOneWidget);
      expect(find.text('Avg HR'), findsOneWidget);
      expect(find.text('54'), findsOneWidget);
      expect(find.text('Breath'), findsOneWidget);
      expect(find.text('14.2'), findsOneWidget);
      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.byIcon(TdIcons.heart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a night with no readings says so and guesses no cause', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.noNightHr(), mode: mode);

      expect(find.text('No reading'), findsOneWidget);
      expect(find.text('No heart rate recorded'), findsOneWidget);
      expect(find.text('No breathing line'), findsOneWidget);
      expect(
        find.textContaining(RegExp('strap', caseSensitive: false)),
        findsNothing,
      );
      expect(find.byIcon(TdIcons.watch), findsNothing);
      expect(find.text('14.2'), findsNothing);
      // The hero and the three signals.
      expect(find.text('\u2014'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '${mode.name}: hrv with an empty heart rate line still draws HRV',
      (tester) async {
        final fixture = NightVitalsFixture.noNightHr();
        when(() => fixture.sleep.fetchNightVitals(any())).thenAnswer(
          (_) async => const NightVitals(dayKey: healthDayKey, hrv: 52),
        );
        when(() => fixture.notes.fetchDay(any())).thenAnswer(
          (_) async => healthNotes(null, slot: NightVitalsController.noteSlot),
        );
        final controller = NightVitalsController(
          dayKey: healthDayKey,
          sleep: fixture.sleep,
          notes: fixture.notes,
          connectivity: fixture.connectivity,
        );
        Get.put(controller);
        await controller.load();
        await _pumpView(tester, mode);

        expect(controller.hasNightHr, isFalse);
        expect(find.text('No heart rate recorded'), findsOneWidget);
        expect(find.text('HRV'), findsOneWidget);
        expect(find.text('52'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('loading draws the three skeletons', (tester) async {
      await _pump(tester, NightVitalsFixture.loading(), mode: mode);

      expect(find.text('Night vitals'), findsOneWidget);
      expect(find.text('47'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed draws the banner, empty score and note', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.failed(), mode: mode);

      expect(find.text("Couldn't load"), findsOneWidget);
      expect(find.text('Night vitals'), findsNWidgets(2));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('LOWEST HEART RATE'), findsOneWidget);
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offline shows the saved copy and its time', (tester) async {
      await _pump(tester, NightVitalsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
      expect(find.text('saved copy'), findsOneWidget);
      expect(find.text('47'), findsOneWidget);
      expect(find.text('Lowest at 03:40'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an online server failure does not blame the connection', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.failed(), mode: mode);

      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text('check your connection'), findsNothing);
    });

    testWidgets('an offline failure blames the connection', (tester) async {
      final fixture = NightVitalsFixture.failed();
      fixture.connectivity.offline.value = true;
      await _pump(tester, fixture, mode: mode);

      expect(find.text('check your connection'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsNothing);
    });
  }

  testWidgets('a two and a half hour hole stays blank on the time axis', (
    tester,
  ) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        _night(
          hr: [
            // To 02:18, then from 04:48 on.
            for (var minute = 0; minute <= 200; minute += 5)
              _point(minute, minute == 195 ? 49 : 58),
            for (var minute = 350; minute < 466; minute += 5)
              _point(minute, 57),
          ],
          breath: [
            for (var minute = 0; minute < 466; minute += 5)
              _point(minute, 14.2),
          ],
        ),
      ),
    );
    final heart = await _inkedColumns(tester, _charts().first);
    final breath = await _inkedColumns(tester, _charts().last);
    final width = tester.getSize(_charts().first).width;

    // The ring at 02:13 reaches 13 px past its point, then nothing until 04:48.
    final blankFrom = (195 / 466 * width).ceil() + 14;
    final blankTo = (350 / 466 * width).floor() - 2;
    expect(blankTo - blankFrom, greaterThan(60));
    for (var x = blankFrom; x < blankTo; x++) {
      expect(heart.contains(x), isFalse, reason: 'column $x');
      expect(breath.contains(x), isTrue, reason: 'column $x');
    }

    // 02:15 falls after the 01:33 label.
    final label = tester.getCenter(find.text('01:33')).dx;
    final ring = tester.getTopLeft(_charts().first).dx + 195 / 466 * width;
    expect(ring, greaterThan(label));
  });

  testWidgets('lines that start apart keep one axis', (tester) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        _night(
          hr: [
            for (var minute = 240; minute < 466; minute += 5)
              _point(minute, 58),
          ],
          breath: [
            for (var minute = 0; minute < 240; minute += 5)
              _point(minute, 14.2),
          ],
        ),
      ),
    );
    final heart = await _inkedColumns(tester, _charts().first);
    final breath = await _inkedColumns(tester, _charts().last);
    final middle = tester.getSize(_charts().first).width * 240 / 466;

    expect(heart.every((x) => x >= middle - 3), isTrue);
    expect(breath.every((x) => x <= middle + 3), isTrue);
    // The served low at 02:15 has no point, so no ring; its words stay.
    expect(find.text('Lowest at 02:15'), findsOneWidget);
  });

  testWidgets('a bucket that opens before sleep stays on the plot', (
    tester,
  ) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        _night(hr: [_point(-3, 60), _point(2, 58)], breath: [_point(100, 14)]),
      ),
    );
    final heart = await _inkedColumns(tester, _charts().first);
    final breath = await _inkedColumns(tester, _charts().last);

    expect(heart, contains(0));
    // A lone reading is a dot at its own time.
    final width = tester.getSize(_charts().first).width;
    expect(breath.length, inInclusiveRange(4, 7));
    expect(
      breath.reduce((a, b) => a + b) / breath.length,
      closeTo(100 / 466 * width, 1.5),
    );
  });

  testWidgets('one reading without a sleep window is one centred dot', (
    tester,
  ) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        NightVitals(
          dayKey: healthDayKey,
          hrMin: 58,
          hrSeries: [_point(100, 58)],
        ),
      ),
    );
    final heart = await _inkedColumns(tester, _charts());
    final width = tester.getSize(_charts()).width;

    expect(heart.reduce((a, b) => a + b) / heart.length, closeTo(width / 2, 1));
    expect(find.text('No breathing line'), findsOneWidget);
    expect(
      tester.getCenter(find.text('00:38')).dx,
      closeTo(tester.getCenter(_charts()).dx, 1),
    );
  });

  testWidgets('breathing without heart rate is still drawn', (tester) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        _night(
          breath: [
            for (var minute = 0; minute < 150; minute += 5)
              _point(minute, 14.2),
            for (var minute = 300; minute < 466; minute += 5)
              _point(minute, 14.2),
          ],
        ),
      ),
    );

    expect(find.text('No reading'), findsOneWidget);
    expect(find.text('No heart rate recorded'), findsOneWidget);
    expect(find.text('No breathing line'), findsNothing);
    expect(find.text('14.2'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    // The hero and Avg HR.
    expect(find.text('\u2014'), findsNWidgets(2));
    expect(find.text('01:33'), findsOneWidget);

    final breath = await _inkedColumns(tester, _charts());
    final width = tester.getSize(_charts()).width;
    expect(breath, contains(2));
    expect(breath, isNot(contains((225 / 466 * width).round())));
    expect(breath, contains((400 / 466 * width).round()));
  });

  testWidgets('a served low stays when its line is missing', (tester) async {
    await _pump(
      tester,
      NightVitalsFixture.of(
        const NightVitals(dayKey: healthDayKey, hrMin: 47, hrAvgAsleep: 57),
      ),
    );

    expect(find.text('47'), findsOneWidget);
    expect(find.text('No reading'), findsNothing);
    expect(find.text('No heart rate recorded'), findsOneWidget);
  });

  testWidgets('a screen reader hears each line once', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      NightVitalsFixture.of(
        _night(
          hr: [_point(0, 58), _point(5, 47), _point(200, 62)],
          breath: [_point(0, 14.2), _point(5, 14.2)],
        ),
      ),
    );

    expect(
      find.bySemanticsLabel('Heart rate, 22:58 to 06:44, 47 to 62 bpm, 1 gap'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Breathing, 22:58 to 06:44, 14.2 breaths a minute'),
      findsOneWidget,
    );
    handle.dispose();
  });

  for (final (width, scale) in [(320.0, 1.3), (320.0, 2.0), (412.0, 1.3)]) {
    testWidgets('the night fits ${width.round()} dp at $scale text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await NightVitalsFixture.noNightHr().put().load();
      await _pumpView(tester, TdMode.light, size: Size(width, 760));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      resetGetx();

      NightVitalsFixture.lines().put();
      await _pumpView(tester, TdMode.light, size: Size(width, 760));

      expect(tester.takeException(), isNull);
      for (final element in find.byType(Text).evaluate()) {
        final box = tester.getRect(find.byWidget(element.widget));
        expect(box.right, lessThanOrEqualTo(width), reason: '$element');
      }
      // Each figure stays on one line.
      final figures = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_SignalTile',
      );
      expect(figures, findsNWidgets(3));
      expect(
        tester.getSize(figures.at(1)).height,
        tester.getSize(figures.at(2)).height,
      );
    });
  }
}
