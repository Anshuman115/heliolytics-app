// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

void main() {
  testWidgets('a loading frame says Loading once, keeps its button and stays '
      'still', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdLoading(
            child: Column(
              children: [
                TdIconButton(
                  icon: TdIcons.chevronLeft,
                  label: 'Back',
                  onPressed: () {},
                ),
                const TdSkeleton(width: 110, height: 10),
                const TdLoading(
                  child: Column(
                    children: [
                      TdSkeleton(width: 90, height: 52),
                      TdSkeleton(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.semantics.byLabel(TdLoading.label), findsOne);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Back')),
      isSemantics(label: 'Back', isButton: true, hasTapAction: true),
    );
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    semantics.dispose();
  });

  testWidgets('a root that finishes loading falls silent and keeps its child', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Future<void> pump({required bool page, required bool card}) =>
        tester.pumpWidget(
          MaterialApp(
            home: themed(
              TdMode.light,
              TdDayState.on,
              TdLoading(
                loading: page,
                child: Column(
                  children: [
                    const Text('Night'),
                    TdLoading(loading: card, child: const Text('Score')),
                  ],
                ),
              ),
            ),
          ),
        );
    final said = find.semantics.byLabel(TdLoading.label);

    await pump(page: true, card: true);
    final elements = [
      for (final text in ['Night', 'Score']) tester.element(find.text(text)),
    ];
    expect(said, findsOne);

    // The page is done, but the card inside it still loads and says so.
    await pump(page: false, card: true);
    expect(said, findsOne);

    await pump(page: false, card: false);
    expect(said, findsNothing);
    expect([
      for (final text in ['Night', 'Score']) tester.element(find.text(text)),
    ], elements);
    semantics.dispose();
  });
}
