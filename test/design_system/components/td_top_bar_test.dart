// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/design_system/components/td_top_bar.dart';
import 'package:heliolytics/design_system/td_icons.dart';
import 'package:heliolytics/design_system/tokens/td_tokens.g.dart';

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

  penCaptureTests('top-bar', {
    'kind-tab': () => _capture(328, TopBarKind.tab, 'Mon 30 Nov', '84%'),
    'kind-today': () => _capture(328, TopBarKind.today, 'Mon 30 Nov', '84%'),
    'kind-trends': () =>
        _capture(149.5, TopBarKind.trends, 'Trends', '30 days'),
    'kind-trends-entries': () =>
        _capture(255.5, TopBarKind.trendsEntries, 'Trends', '30 days'),
    'kind-today-bell': () =>
        _capture(181, TopBarKind.todayBell, 'Mon 30 Nov', '84%'),
    'kind-day-start': () =>
        _capture(203, TopBarKind.dayStart, 'Mon 30 Nov', '84%'),
    'kind-evening-plan': () =>
        _capture(236, TopBarKind.eveningPlan, 'Mon 30 Nov', '84%'),
    'kind-today-edit': () => _capture(
      309,
      TopBarKind.todayEdit,
      'Mon 30 Nov',
      'Offline',
      muted: true,
    ),
    'kind-today-bell-edit': () =>
        _capture(217, TopBarKind.todayBellEdit, 'Mon 30 Nov', '…', muted: true),
    'kind-you-settings': () =>
        _capture(117.5, TopBarKind.youSettings, 'You', '84%'),
  });
}

Widget _bar(
  TopBarKind kind,
  String title,
  String status, {
  bool muted = false,
}) => SizedBox(
  width: 328,
  child: TdTopBar(kind: kind, title: title, status: status, statusMuted: muted),
);

Widget _capture(
  double width,
  TopBarKind kind,
  String title,
  String status, {
  bool muted = false,
}) {
  final bar = TdTopBar(
    kind: kind,
    title: title,
    status: status,
    statusMuted: muted,
  );
  return SizedBox(
    width: width,
    // Pen's fill-width masters are cropped to the laid-out text width, which
    // can sit a sub-pixel inside Flutter's glyph run. Right-align the row in
    // the same box so the capture keeps the master's width and right edge.
    child: width == 328
        ? bar
        : UnconstrainedBox(
            alignment: Alignment.centerRight,
            constrainedAxis: Axis.vertical,
            clipBehavior: Clip.hardEdge,
            child: bar,
          ),
  );
}
