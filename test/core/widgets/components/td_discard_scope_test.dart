// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/components/td_discard_scope.dart';

import '../../support/component_harness.dart';

Future<void> _open(WidgetTester tester, {required bool dirty}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: const Text('home'),
      routes: {
        '/form': (_) => themed(
          TdMode.dark,
          TdDayState.on,
          TdDiscardScope(
            dirty: dirty,
            child: Builder(
              builder: (context) => TdIconButton(
                icon: Icons.arrow_back,
                label: 'Back',
                onPressed: () => TdDiscardScope.leave(context),
              ),
            ),
          ),
        ),
      },
    ),
  );
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/form');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('back leaves at once when nothing changed', (tester) async {
    await _open(tester, dirty: false);
    await tester.tap(find.byType(TdIconButton));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the arrow and Android back both ask while there are edits', (
    tester,
  ) async {
    await _open(tester, dirty: true);

    await tester.tap(find.byType(TdIconButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.byType(TdIconButton), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
