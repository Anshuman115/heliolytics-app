// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/value_fade.dart';

Future<void> _show(
  WidgetTester tester,
  String day,
  String value, {
  bool reduced = false,
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Center(
        child: ValueFade(entity: day, value: value, child: Text(value)),
      ),
    ),
  ),
);

void main() {
  testWidgets('only a changed value of the same day fades', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, 'mon', '78');
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await _show(tester, 'mon', '78');
    expect(tester.hasRunningAnimations, isFalse);

    await _show(tester, 'mon', '80');
    await tester.pump(const Duration(milliseconds: 75));
    expect(find.text('78'), findsOneWidget);
    expect(find.bySemanticsLabel('78'), findsNothing);
    expect(find.bySemanticsLabel('80'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('78'), findsNothing);

    await _show(tester, 'tue', '61');
    expect(find.text('80'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
    semantics.dispose();
  });

  testWidgets('reduced motion swaps the value at once', (tester) async {
    await _show(tester, 'mon', '78', reduced: true);
    await _show(tester, 'mon', '80', reduced: true);
    await tester.pump();
    expect(find.text('78'), findsNothing);
    expect(find.text('80'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
