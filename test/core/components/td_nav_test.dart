// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: themed(TdMode.light, TdDayState.on, child),
);

void main() {
  group('TdNav', () {
    testWidgets('each icon has a name and the open one says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: TdNav(active: NavTab.trends, onTap: (_) {}),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Today'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Trends')),
        isSemantics(isSelected: true),
      );
      expect(find.bySemanticsLabel('You'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('tapping each tab reports that tab', (tester) async {
      final taps = <NavTab>[];
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: TdNav(active: NavTab.today, onTap: taps.add),
          ),
        ),
      );

      await tester.tap(find.byIcon(TdIcons.house));
      await tester.tap(find.byIcon(TdIcons.grip));
      await tester.tap(find.byIcon(TdIcons.user));

      expect(taps, [NavTab.today, NavTab.trends, NavTab.you]);
    });
  });

  componentGolden('td_nav', {
    'tab-today': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.today)),
    'tab-trends': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.trends)),
    'tab-you': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.you)),
    'tab-none': () => const SizedBox(width: 328, child: TdNav()),
  });

  openPencilCaptureTests('nav', {
    'tab-today': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.today)),
    'tab-trends': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.trends)),
    'tab-you': () =>
        const SizedBox(width: 328, child: TdNav(active: NavTab.you)),
    'tab-none': () => const SizedBox(width: 328, child: TdNav()),
  });
}
