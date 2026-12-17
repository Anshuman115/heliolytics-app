// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';
import 'package:heliolytics/app/modules/data_export/views/data_export_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../data_export_view_support.dart';
import '../../../core/support/component_harness.dart';

Future<void> _pump(WidgetTester tester, DataExportViewFixture fixture) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(720, 1520);
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const DataExportView(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the range picker draws the presets and the zip card', (
    tester,
  ) async {
    final fixture = DataExportViewFixture.rangePicker();
    await _pump(tester, fixture);

    expect(find.text('30'), findsOneWidget);
    expect(find.text('days'), findsOneWidget);
    expect(find.text('RANGE'), findsOneWidget);
    expect(find.text('30 d'), findsOneWidget);
    expect(find.text('CSV · zip'), findsOneWidget);
    expect(find.text('Sleep, heart, stress, activity'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);

    await tester.tap(find.text('7 d'));
    await tester.pumpAndSettle();

    expect(fixture.controller.range.value, ExportRange.days7);
    expect(fixture.controller.from, '2026-11-24');
  });

  testWidgets('the custom pill opens the sheet and Use range applies it', (
    tester,
  ) async {
    final fixture = DataExportViewFixture.rangePicker();
    await _pump(tester, fixture);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    expect(find.text('CUSTOM RANGE'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('CUSTOM RANGE')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('FROM'), findsOneWidget);
    expect(find.text('Use range'), findsOneWidget);

    fixture.controller.setCustomFrom('2026-11-01');
    fixture.controller.setCustomTo('2026-11-30');
    await tester.tap(find.text('Use range'));
    await tester.pumpAndSettle();

    expect(fixture.controller.range.value, ExportRange.custom);
    expect(fixture.controller.from, '2026-11-01');
    expect(fixture.controller.to, '2026-11-30');
    expect(find.text('CUSTOM RANGE'), findsNothing);
  });

  testWidgets('the exporting state cancels the job once', (tester) async {
    final fixture = DataExportViewFixture.exporting();
    await _pump(tester, fixture);

    expect(find.text('62%'), findsOneWidget);
    expect(find.text('PACKING'), findsOneWidget);
    expect(find.text('3 / 5 tables'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verify(() => fixture.exports.cancel('exp_09')).called(1);
  });

  testWidgets('the ready state saves only through the capability', (
    tester,
  ) async {
    final fixture = DataExportViewFixture.ready();
    await _pump(tester, fixture);

    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('hl-export-30d.zip'), findsOneWidget);
    expect(find.text('5 tables · 6.2 MB'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Save to files'), findsOneWidget);
    expect(fixture.controller.saved, isFalse);

    await tester.tap(find.text('Save to files'));
    await tester.pumpAndSettle();

    expect(fixture.controller.saved, isTrue);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('the failed state retries the same export', (tester) async {
    final fixture = DataExportViewFixture.failed();
    await _pump(tester, fixture);

    expect(find.text('Export failed'), findsWidgets);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    verify(
      () => fixture.exports.startRange(from: '2026-11-01', to: '2026-11-30'),
    ).called(1);
  });

  testWidgets('the offline state keeps the picker and names the cloud', (
    tester,
  ) async {
    final fixture = DataExportViewFixture.offline();
    await _pump(tester, fixture);

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Export needs the cloud'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('a failed save shows the action line and never saved', (
    tester,
  ) async {
    final fixture = DataExportViewFixture.build(
      job: dataExportReadyJob(),
      actionFailure: ExportActionFailure.unavailable,
    );
    await _pump(tester, fixture);

    expect(find.text('Not available on this phone yet'), findsWidgets);
    expect(fixture.controller.saved, isFalse);
  });

  testWidgets('the custom sheet draws the range days', (tester) async {
    final fixture = DataExportViewFixture.customRange();
    await _pump(tester, fixture);

    expect(find.text('CUSTOM RANGE'), findsOneWidget);
    expect(find.text('FROM'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('Up to one year.'), findsOneWidget);
  });
}
