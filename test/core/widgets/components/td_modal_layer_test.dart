// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';

import '../../support/component_harness.dart';

const _sheet = Key('sheet');
const _dialog = Key('dialog');

/// A page with a button and a field, and one modal host over it.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final FocusNode pageField = FocusNode();
  final List<String> log = [];
  Key? open;
  String line = 'first';
  double height = 200;
  bool dismissible = true;

  void show(Key? modal) => setState(() => open = modal);
  void rebuild(VoidCallback change) => setState(change);

  void _close(String by) {
    log.add(by);
    show(null);
  }

  @override
  void dispose() {
    pageField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TdSheetScope(
    open: open != null,
    onClose: dismissible ? () => _close('back') : null,
    child: Material(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                TextField(focusNode: pageField),
                TextButton(
                  onPressed: () => log.add('page'),
                  child: const Text('Page button'),
                ),
              ],
            ),
          ),
          // Under the sheet's own button, so a tap that falls through counts.
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 200,
              width: double.infinity,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => log.add('page'),
              ),
            ),
          ),
          TdModalLayer(
            label: open == _dialog ? 'A question' : 'A sheet',
            onDismiss: dismissible ? () => _close('scrim') : null,
            alignment: open == _dialog
                ? Alignment.center
                : Alignment.bottomCenter,
            child: open == null
                ? null
                : SizedBox(
                    key: open,
                    width: double.infinity,
                    height: height,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Text(line),
                          const TextField(),
                          TextButton(
                            onPressed: () => _close('action'),
                            child: const Text('Act'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  Future<_HostState> pump(
    WidgetTester tester, {
    bool still = false,
    double textScale = 1,
    EdgeInsets keyboard = EdgeInsets.zero,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(textScale),
            viewInsets: keyboard,
          ),
          child: app!,
        ),
        home: themed(TdMode.light, TdDayState.on, const _Host()),
      ),
    );
    return tester.state(find.byType(_Host));
  }

  double opacity(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find
            .descendant(
              of: find.byType(TdModalLayer),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  double bottom(WidgetTester tester, Key modal) =>
      tester.getRect(find.byKey(modal)).bottom;

  testWidgets('a sheet fades and rises in over 180 ms', (tester) async {
    final host = await pump(tester);
    host.show(_sheet);
    await tester.pump();
    expect(opacity(tester), 0);
    expect(bottom(tester, _sheet), 656);

    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(tester), inExclusiveRange(0.5, 1));
    expect(bottom(tester, _sheet), inExclusiveRange(640, 648));

    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(tester), 1);
    expect(bottom(tester, _sheet), 640);
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a dialog fades in where it stands', (tester) async {
    final host = await pump(tester);
    host.show(_dialog);
    await tester.pump();
    expect(tester.getCenter(find.byKey(_dialog)).dy, 320);
    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(tester), inExclusiveRange(0, 1));
    expect(tester.getCenter(find.byKey(_dialog)).dy, 320);
  });

  testWidgets('reopening half way out goes on from where the sheet is', (
    tester,
  ) async {
    final host = await pump(tester);
    host.show(_sheet);
    await tester.pumpAndSettle();
    host.show(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final leaving = opacity(tester);
    expect(leaving, inExclusiveRange(0, 1));

    host.show(_sheet);
    await tester.pump();
    expect(opacity(tester), moreOrLessEquals(leaving));
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacity(tester), greaterThan(leaving));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);

    await tester.tap(find.text('Act'));
    expect(host.log, ['action']);
  });

  testWidgets('one modal takes the place of another at once', (tester) async {
    final host = await pump(tester);
    host.show(_sheet);
    await tester.pumpAndSettle();
    host.show(_dialog);
    await tester.pump();
    expect(find.byKey(_sheet), findsNothing);
    expect(find.byKey(_dialog), findsOneWidget);
    expect(opacity(tester), 1);

    host.show(null);
    await tester.pumpAndSettle();
    expect(find.byKey(_dialog), findsNothing);
  });

  testWidgets('new values show in the open sheet without a second entrance', (
    tester,
  ) async {
    final host = await pump(tester);
    host.show(_sheet);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'typed');
    host.rebuild(() => host.line = 'second');
    await tester.pump();
    expect(find.text('second'), findsOneWidget);
    expect(find.text('typed'), findsOneWidget);
    expect(opacity(tester), 1);
    expect(bottom(tester, _sheet), 640);
  });

  testWidgets('a second tap while the sheet leaves reaches nothing', (
    tester,
  ) async {
    final host = await pump(tester);
    host.show(_sheet);
    await tester.pumpAndSettle();
    final act = tester.getCenter(find.text('Act'));
    await tester.tapAt(act);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(act);
    await tester.tapAt(tester.getCenter(find.text('Page button')));
    expect(host.log, ['action']);

    await tester.pumpAndSettle();
    await tester.tapAt(act);
    expect(host.log, ['action', 'page']);
  });

  testWidgets('a tap on the scrim closes only a modal that may be left', (
    tester,
  ) async {
    final host = await pump(tester);
    host
      ..dismissible = false
      ..show(_sheet);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Page button')));
    expect(host.log, isEmpty);

    host.rebuild(() => host.dismissible = true);
    await tester.pump();
    await tester.tapAt(const Offset(180, 300));
    expect(host.log, ['scrim']);
  });

  testWidgets('a screen reader meets the modal alone, by its name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final host = await pump(tester);
    expect(find.semantics.byLabel('Page button'), findsOne);

    host.show(_sheet);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Page button'), findsNothing);
    expect(find.semantics.byLabel('Act'), findsOne);
    expect(
      tester.getSemantics(find.bySemanticsLabel('A sheet')),
      containsSemantics(scopesRoute: true, namesRoute: true),
    );

    host.show(null);
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Page button'), findsOne);
    expect(find.semantics.byLabel('Act'), findsNothing);
    semantics.dispose();
  });

  testWidgets('focus moves into the modal and back to the page', (
    tester,
  ) async {
    final host = await pump(tester);
    host.pageField.requestFocus();
    await tester.pump();
    expect(host.pageField.hasFocus, isTrue);

    host.show(_sheet);
    await tester.pumpAndSettle();
    expect(host.pageField.hasFocus, isFalse);
    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(host.pageField.hasFocus, isFalse);

    host.show(null);
    await tester.pumpAndSettle();
    expect(host.pageField.hasFocus, isTrue);
  });

  testWidgets('Back while a sheet leaves is the page\'s', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('Home')),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => themed(TdMode.light, TdDayState.on, const _Host()),
      ),
    );
    await tester.pumpAndSettle();
    final host = tester.state<_HostState>(find.byType(_Host))..show(_sheet);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(host.log, ['back']);
    expect(find.byKey(_sheet), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(host.log, ['back']);
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(_Host), findsNothing);
  });

  testWidgets('reduced motion opens and closes in one frame', (tester) async {
    final host = await pump(tester, still: true);
    host.show(_sheet);
    await tester.pump();
    expect(opacity(tester), 1);
    expect(bottom(tester, _sheet), 640);
    host.show(null);
    await tester.pump();
    expect(find.byKey(_sheet), findsNothing);
  });

  testWidgets('a sheet stands on the keyboard', (tester) async {
    final host = await pump(
      tester,
      keyboard: const EdgeInsets.only(bottom: 250),
    );
    host.show(_sheet);
    await tester.pumpAndSettle();
    expect(bottom(tester, _sheet), 390);
  });

  testWidgets('a sheet taller than the screen scrolls to its last action', (
    tester,
  ) async {
    final host = await pump(tester, textScale: 2);
    host
      ..height = 900
      ..line = 'a long line of words ' * 20
      ..show(_sheet);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(_sheet)).top, 0);
    await tester.ensureVisible(find.text('Act'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Act'));
    expect(host.log, ['action']);
  });

  testWidgets('a see-through route moves with its own animation', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('Home')),
    );
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => themed(
          TdMode.light,
          TdDayState.on,
          TdRouteModal(
            label: 'A sheet',
            onDismiss: navigator.currentState!.pop,
            child: const SizedBox(key: _sheet, height: 200),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bottom(tester, _sheet), inExclusiveRange(600, 616));
    await tester.pumpAndSettle();
    expect(bottom(tester, _sheet), 600);

    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(bottom(tester, _sheet), inExclusiveRange(600, 616));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });
}
