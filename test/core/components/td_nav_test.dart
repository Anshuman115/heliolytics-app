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

  group('TdNavScope', () {
    /// The chip fill of [tab] on the one nav, 0 to 1.
    double fillOf(WidgetTester tester, IconData tab) {
      final chip = tester.widget<Container>(
        find
            .ancestor(of: find.byIcon(tab), matching: find.byType(Container))
            .first,
      );
      final color = (chip.decoration as BoxDecoration?)?.color;
      return color == null ? 0 : color.a / TdColors.lightOn.navon.a;
    }

    Widget host(NavTab selected, {bool reduced = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: themed(
          TdMode.light,
          TdDayState.on,
          TdNavScope(
            selected: selected,
            child: TdNav(key: ValueKey(selected), active: selected),
          ),
        ),
      ),
    );

    testWidgets('the chip fades to a tab whose nav is new, once', (
      tester,
    ) async {
      await tester.pumpWidget(host(NavTab.today));
      expect(fillOf(tester, TdIcons.house), 1);

      await tester.pumpWidget(host(NavTab.trends));
      await tester.pump(const Duration(milliseconds: 40));
      final incoming = fillOf(tester, TdIcons.grip);
      expect(incoming, inExclusiveRange(0, 1));
      expect(fillOf(tester, TdIcons.house), closeTo(1 - incoming, 0.001));

      await tester.pumpWidget(host(NavTab.today));
      expect(fillOf(tester, TdIcons.grip), closeTo(incoming, 0.001));
      await tester.pumpAndSettle();
      expect(fillOf(tester, TdIcons.house), 1);
      expect(fillOf(tester, TdIcons.grip), 0);

      await tester.pumpWidget(host(NavTab.today));
      expect(tester.binding.transientCallbackCount, 0);
      expect(fillOf(tester, TdIcons.house), 1);
    });

    testWidgets('with reduced motion the chip is there at once', (
      tester,
    ) async {
      await tester.pumpWidget(host(NavTab.today, reduced: true));
      await tester.pumpWidget(host(NavTab.you, reduced: true));
      expect(fillOf(tester, TdIcons.user), 1);
      expect(fillOf(tester, TdIcons.house), 0);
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
