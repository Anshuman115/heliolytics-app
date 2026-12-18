// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: themed(TdMode.light, TdDayState.on, child),
);

void main() {
  group('TdTopBar', () {
    testWidgets('today edit bell, tag and edit report taps', (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: TdTopBar(
              kind: TopBarKind.todayEdit,
              title: 'Mon 30 Nov',
              status: 'Offline',
              statusMuted: true,
              onBell: () => calls.add('bell'),
              onTag: () => calls.add('tag'),
              onEdit: () => calls.add('edit'),
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(TdIcons.bell));
      await tester.tap(find.text('+ tag'));
      await tester.tap(find.text('Edit'));

      expect(calls, ['bell', 'tag', 'edit']);
    });

    testWidgets('the Trends entries are drawn only with their callbacks', (
      tester,
    ) async {
      Future<void> pump({
        VoidCallback? onRecaps,
        VoidCallback? onInfo,
        VoidCallback? onTagInsights,
      }) => tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: TdTopBar(
              kind: TopBarKind.trendsEntries,
              title: 'Trends',
              status: '30 days',
              onRecaps: onRecaps,
              onInfo: onInfo,
              onTagInsights: onTagInsights,
            ),
          ),
        ),
      );

      await pump();
      expect(find.text('30 days'), findsOneWidget);
      expect(find.byIcon(TdIcons.calendarDays), findsNothing);
      expect(find.byIcon(TdIcons.info), findsNothing);
      expect(find.byIcon(TdIcons.tags), findsNothing);

      final calls = <String>[];
      await pump(
        onRecaps: () => calls.add('recaps'),
        onInfo: () => calls.add('info'),
      );
      expect(find.byIcon(TdIcons.tags), findsNothing);
      await tester.tap(find.byIcon(TdIcons.calendarDays));
      await tester.tap(find.byIcon(TdIcons.info));

      await pump(onTagInsights: () => calls.add('tags'));
      expect(find.byIcon(TdIcons.calendarDays), findsNothing);
      await tester.tap(find.byIcon(TdIcons.tags));

      expect(calls, ['recaps', 'info', 'tags']);
    });

    testWidgets('the edge states colour the status and keep an ink dot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: Builder(
              builder: (context) => TdTopBar(
                kind: TopBarKind.todayBell,
                title: 'Mon 30 Nov',
                status: 'Offline',
                statusColor: context.td.acx,
              ),
            ),
          ),
        ),
      );

      final td = tester.element(find.byType(TdTopBar)).td;
      final status = tester.widget<Text>(find.text('Offline'));
      expect(status.style?.color, td.acx);
      final dot = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(TdTopBar),
              matching: find.byType(Container),
            )
            .last,
      );
      expect((dot.decoration! as BoxDecoration).color, td.ink);
    });
  });

  componentGolden('td_top_bar', {
    'kind-tab': () => _bar(TopBarKind.tab, 'Mon 30 Nov', '84%'),
    'kind-today': () => _bar(TopBarKind.today, 'Mon 30 Nov', '84%'),
    'kind-trends': () => _bar(TopBarKind.trends, 'Trends', '30 days'),
    'kind-trends-entries': () =>
        _bar(TopBarKind.trendsEntries, 'Trends', '30 days'),
    'kind-today-bell': () => _bar(TopBarKind.todayBell, 'Mon 30 Nov', '84%'),
    'kind-day-start': () => _bar(TopBarKind.dayStart, 'Mon 30 Nov', '84%'),
    'kind-evening-plan': () =>
        _bar(TopBarKind.eveningPlan, 'Mon 30 Nov', '84%'),
    'kind-today-edit': () =>
        _bar(TopBarKind.todayEdit, 'Mon 30 Nov', 'Offline', muted: true),
    'kind-today-bell-edit': () =>
        _bar(TopBarKind.todayBellEdit, 'Mon 30 Nov', '…', muted: true),
    'kind-you-settings': () => _bar(TopBarKind.youSettings, 'You', '84%'),
  });

  openPencilCaptureTests('top-bar', {
    'kind-tab': () => _bar(TopBarKind.tab, 'Mon 30 Nov', '84%'),
    'kind-today': () => _bar(TopBarKind.today, 'Mon 30 Nov', '84%'),
    'kind-trends': () => _bar(TopBarKind.trends, 'Trends', '30 days'),
    'kind-trends-entries': () =>
        _bar(TopBarKind.trendsEntries, 'Trends', '30 days'),
    'kind-today-bell': () => _bar(TopBarKind.todayBell, 'Mon 30 Nov', '84%'),
    'kind-day-start': () => _bar(TopBarKind.dayStart, 'Mon 30 Nov', '84%'),
    'kind-evening-plan': () =>
        _bar(TopBarKind.eveningPlan, 'Mon 30 Nov', '84%'),
    'kind-today-edit': () =>
        _bar(TopBarKind.todayEdit, 'Mon 30 Nov', 'Offline', muted: true),
    'kind-today-bell-edit': () =>
        _bar(TopBarKind.todayBellEdit, 'Mon 30 Nov', '…', muted: true),
    'kind-you-settings': () => _bar(TopBarKind.youSettings, 'You', '84%'),
  });
}

Widget _bar(
  TopBarKind kind,
  String title,
  String status, {
  bool muted = false,
}) => SizedBox(
  width: 328,
  child: TdTopBar(
    kind: kind,
    title: title,
    status: status,
    statusMuted: muted,
    onBoard: () {},
    onRecaps: () {},
    onInfo: () {},
    onTagInsights: () {},
  ),
);
