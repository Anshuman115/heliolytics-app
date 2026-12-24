// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';

const Key _footerKey = ValueKey('footer');

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  FakeViewPadding? padding,
  FakeViewPadding? insets,
  Widget? top,
  Widget? bottom,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  if (padding != null) {
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
  }
  if (insets != null) {
    tester.view.viewInsets = insets;
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: TdScreen(top: top, bottom: bottom, child: child),
    ),
  );
  await tester.pumpAndSettle();
}

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

void main() {
  testWidgets('the pinned action stays above the keyboard', (tester) async {
    await _pump(
      tester,
      const SizedBox(height: 100),
      insets: const FakeViewPadding(bottom: 300),
      bottom: const Text('send', key: _footerKey),
    );

    final footer = tester.getRect(find.byKey(_footerKey));
    expect(footer.bottom, 760 - 300 - TdScreen.screenPadding.bottom);
  });

  testWidgets('a short page fills the screen and pushes its footer down', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('top'),
          Spacer(),
          Text('footer', key: _footerKey),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    final footer = tester.getRect(find.byKey(_footerKey));
    expect(footer.bottom, 760 - TdScreen.screenPadding.bottom);
    expect(_position(tester).maxScrollExtent, 0);
  });

  testWidgets('a tall page scrolls instead of overflowing', (tester) async {
    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 1400, key: ValueKey('tall')),
          Text('footer', key: _footerKey),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(_position(tester).maxScrollExtent, greaterThan(0));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, greaterThan(0));
  });

  testWidgets('an open keyboard scrolls the page and keeps the field visible', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 600),
          TextField(),
          Spacer(),
          Text('footer', key: _footerKey),
        ],
      ),
      insets: const FakeViewPadding(bottom: 300),
    );

    expect(tester.takeException(), isNull);
    expect(_position(tester).maxScrollExtent, greaterThan(0));

    await tester.showKeyboard(find.byType(TextField));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(760 - 300));
  });

  testWidgets('a pinned top stays put while the body scrolls', (tester) async {
    await _pump(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 1400),
          Text('footer', key: _footerKey),
        ],
      ),
      top: const SizedBox(key: ValueKey('bar'), height: 42, child: Text('bar')),
    );

    expect(tester.takeException(), isNull);
    final before = tester.getRect(find.byKey(const ValueKey('bar')));
    expect(before.top, 0);
    expect(before.left, TdScreen.screenPadding.left);
    expect(before.right, 360 - TdScreen.screenPadding.right);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(_position(tester).pixels, greaterThan(0));
    expect(tester.getRect(find.byKey(const ValueKey('bar'))), before);
  });

  testWidgets('the content starts below the top padding', (tester) async {
    await _pump(
      tester,
      const Text('top', key: ValueKey('top')),
      padding: const FakeViewPadding(top: 24),
    );

    final top = tester.getRect(find.byKey(const ValueKey('top')));
    expect(top.top, 24 + TdScreen.screenPadding.top);
  });
}
