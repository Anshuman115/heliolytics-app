// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: themed(TdMode.light, TdDayState.on, child),
);

void main() {
  group('TdTopBar', () {
    testWidgets('Back to today and Edit report taps', (tester) async {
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
              onToday: () => calls.add('today'),
              onEdit: () => calls.add('edit'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Back to today'));
      await tester.tap(find.text('Edit'));

      expect(calls, ['today', 'edit']);
    });

    testWidgets('Start workout sits before the status and reports its tap', (
      tester,
    ) async {
      var started = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 328,
            child: TdTopBar(
              kind: TopBarKind.dayStart,
              title: 'Mon 30 Nov',
              status: '84%',
              onStart: () => started++,
            ),
          ),
        ),
      );

      expect(
        tester.getCenter(find.text('Start workout')).dx,
        lessThan(tester.getCenter(find.text('84%')).dx),
      );
      await tester.tap(find.text('Start workout'));
      expect(started, 1);
    });

    testWidgets('at twice the text size only the status is shortened', (
      tester,
    ) async {
      await loadOpenPencilFonts();
      await tester.pumpWidget(
        _host(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 328,
              child: TdTopBar(
                kind: TopBarKind.todayEdit,
                title: 'Wed 30 Sep',
                status: 'Bluetooth off',
                onPreviousDay: () {},
                onToday: () {},
                onEdit: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      for (final label in ['Wed 30 Sep', 'Back to today', 'Edit']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity)),
          reason: label,
        );
      }
      expect(
        tester.getRect(find.text('Edit')).right,
        lessThanOrEqualTo(tester.getRect(find.byType(TdTopBar)).right),
      );
    });

    testWidgets('the battery level stays readable at twice the text size', (
      tester,
    ) async {
      await loadOpenPencilFonts();
      await tester.pumpWidget(
        _host(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 288,
              child: TdTopBar(
                kind: TopBarKind.tab,
                title: 'Mon 30 Nov',
                status: '84%',
                statusIcon: TdIcons.batteryFull,
                onPreviousDay: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final level = tester.renderObject<RenderParagraph>(find.text('84%'));
      expect(
        level.size.width,
        greaterThanOrEqualTo(level.getMaxIntrinsicWidth(double.infinity)),
      );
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
                kind: TopBarKind.tab,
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

  componentGolden('td_top_bar', _kinds);
  openPencilCaptureTests('top-bar', _kinds);
}

final Map<String, Widget Function()> _kinds = {
  'kind-tab': () => _bar(TopBarKind.tab, 'Mon 30 Nov', '84%'),
  'kind-trends': () => _bar(TopBarKind.trends, 'Trends', '30 days'),
  'kind-trends-entries': () =>
      _bar(TopBarKind.trendsEntries, 'Trends', '30 days'),
  'kind-day-start': () => _bar(TopBarKind.dayStart, 'Mon 30 Nov', '84%'),
  'kind-evening-plan': () => _bar(TopBarKind.eveningPlan, 'Mon 30 Nov', '84%'),
  'kind-today-edit': () =>
      _bar(TopBarKind.todayEdit, 'Mon 30 Nov', 'Offline', muted: true),
  'kind-you-settings': () => _bar(TopBarKind.youSettings, 'You', '84%'),
};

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
