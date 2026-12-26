// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

/// Each row as a 320 px phone draws it, with the longest words it carries.
final Map<String, (Widget, double)> _rows = {
  'area row': (
    TdAreaRow(
      icon: TdIcons.slidersHorizontal,
      label: 'Heart-rate zones',
      value: 'Metric, 24-hour, week starts Monday',
      onTap: () {},
    ),
    64,
  ),
  'switch row': (
    TdSwitchRow(
      title: 'Smart wake',
      subtitle: 'Up to 30 minutes early',
      value: true,
      onChanged: (_) {},
    ),
    39,
  ),
  'dense switch row': (
    TdSwitchRow(
      dense: true,
      title: 'Band alerts',
      subtitle: 'Forwarding calls and the apps you allow to your strap',
      value: true,
      onChanged: (_) {},
    ),
    // 35 under the row's 2 px top padding.
    37,
  ),
  'list row': (
    TdListRow(
      icon: TdIcons.bell,
      label: 'Band alerts',
      value: 'Setup required',
      valueDotColor: const Color(0xFF5A7A0C),
      onTap: () {},
    ),
    33,
  ),
  'list row with a pill': (
    TdListRow(
      icon: TdIcons.keyRound,
      label: 'Authentication key',
      valueWidget: const TdPill(
        label: 'Required',
        tone: PillTone.well,
        size: PillSize.status,
      ),
      onTap: () {},
    ),
    33,
  ),
  'back bar': (const TdBackBar(title: 'Workout detection settings'), 42),
  'toast with an action': (
    TdToast(
      icon: TdIcons.check,
      label: 'Last night was deleted',
      action: TdPill(label: 'Undo', onTap: () {}),
    ),
    51,
  ),
};

void main() {
  setUpAll(loadOpenPencilFonts);

  Future<void> pump(WidgetTester tester, Widget row, double scale) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: themed(
              TdMode.light,
              TdDayState.on,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(alignment: Alignment.topCenter, child: row),
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final MapEntry(key: name, value: (row, height)) in _rows.entries) {
    testWidgets('the $name keeps its height, and grows to show every word of '
        'enlarged text', (tester) async {
      await pump(tester, row, 1);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(row.runtimeType)).height, height);

      for (final scale in [1.3, 2.0]) {
        await pump(tester, row, scale);
        expect(tester.takeException(), isNull, reason: '$scale');
        final box = tester.getRect(find.byType(row.runtimeType));
        expect(box.height, greaterThanOrEqualTo(height));
        final texts = find.descendant(
          of: find.byType(row.runtimeType),
          matching: find.byType(RichText),
        );
        for (final element in texts.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          final rect =
              paragraph.localToGlobal(Offset.zero) & paragraph.size;
          final reason = '${paragraph.text.toPlainText()} at $scale';
          expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
          expect(box.contains(rect.topLeft), isTrue, reason: reason);
          expect(rect.bottom, lessThanOrEqualTo(box.bottom), reason: reason);
          expect(rect.right, lessThanOrEqualTo(box.right), reason: reason);
        }
      }
    });
  }

  testWidgets('a list value sits beside its label, or below it when it cannot '
      'fit', (tester) async {
    final (row, _) = _rows['list row']!;
    await pump(tester, row, 1);
    final label = tester.getRect(find.text('Band alerts'));
    final value = tester.getRect(find.text('Setup required'));
    expect(value.center.dy, label.center.dy);
    expect(
      value.right,
      tester.getRect(find.byIcon(TdIcons.chevronRight)).left - TdSize.sp10,
    );

    await pump(tester, row, 2);
    expect(
      tester.getRect(find.text('Setup required')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Band alerts')).bottom),
    );
  });

  test('tabular figures give every digit of the sans font one width', () {
    double widthOf(String text, {bool tabular = true}) {
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: 40,
            fontWeight: TdWeight.fwBold,
            fontFeatures: tabular ? tdTabularFigures : null,
          ),
        ),
      )..layout();
      addTearDown(painter.dispose);
      return painter.width;
    }

    expect(widthOf('111', tabular: false), isNot(widthOf('000', tabular: false)));
    expect(widthOf('111'), widthOf('000'));
    expect(widthOf('12:47'), widthOf('09:38'));
  });

  testWidgets('at twice the text size no word is broken across lines', (
    tester,
  ) async {
    for (final row in <Widget>[
      // The settings card pads its rows by 18.
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: TdAreaRow(
          icon: TdIcons.slidersHorizontal,
          label: 'Preferences',
          value: 'Notifications',
          onTap: () {},
        ),
      ),
      for (final size in TdBannerSize.values)
        TdBanner(
          icon: TdIcons.cloudOff,
          title: 'Preferences not saved',
          subtitle: 'Disconnected from the strap',
          actionLabel: 'Open settings',
          onAction: () {},
          size: size,
        ),
    ]) {
      await pump(tester, row, 2);
      expect(tester.takeException(), isNull);
      for (final element in find.byType(RichText).evaluate()) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(paragraph.getMinIntrinsicWidth(double.infinity)),
          reason: '${paragraph.text.toPlainText()} in $row',
        );
      }
    }
  });

  testWidgets('a button takes a second line only for enlarged text', (
    tester,
  ) async {
    const label = 'Use mobile data for this upload';
    const button = SizedBox(width: 200, child: TdButton(label: label));
    RenderParagraph text() => tester.renderObject(find.text(label));

    await pump(tester, button, 1);
    expect(tester.getSize(find.byType(TdButton)).height, 48);
    final line = text().size.height;

    await pump(tester, button, 1.3);
    expect(tester.takeException(), isNull);
    expect(text().didExceedMaxLines, isFalse);
    expect(text().size.height, greaterThan(line * 2));
    expect(
      tester.getSize(find.byType(TdButton)).height,
      greaterThanOrEqualTo(text().size.height),
    );
  });
}
