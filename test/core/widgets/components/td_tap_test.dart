import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

const _icon = Key('icon');
const _other = Key('other');

double _opacityOf(WidgetTester tester, Key key) => tester
    .widget<FadeTransition>(
      find
          .descendant(
            of: find.byKey(key),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

void main() {
  late List<String> taps;

  setUp(() => taps = []);

  Widget target(Key key, {double size = 16, bool on = true, Widget? child}) =>
      TdTap(
        key: key,
        onTap: on ? () => taps.add('$key') : null,
        child: SizedBox.square(dimension: size, child: child),
      );

  Future<void> pump(WidgetTester tester, List<Widget> children) =>
      tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TdTapScope(child: Stack(children: children)),
        ),
      );

  testWidgets('a near miss reaches a small target, a far one does not', (
    tester,
  ) async {
    await pump(tester, [Positioned(left: 100, top: 100, child: target(_icon))]);

    await tester.tapAt(const Offset(90, 125));
    expect(taps, ['$_icon']);

    await tester.tapAt(const Offset(80, 108));
    await tester.tapAt(const Offset(108, 140));
    expect(taps, ['$_icon']);
  });

  testWidgets('between two small targets the nearer one wins', (tester) async {
    await pump(tester, [
      Positioned(left: 100, top: 100, child: target(_icon)),
      Positioned(left: 130, top: 100, child: target(_other)),
    ]);

    await tester.tapAt(const Offset(119, 108));
    await tester.tapAt(const Offset(127, 108));
    expect(taps, ['$_icon', '$_other']);
  });

  testWidgets('a small target inside a tappable card takes the near miss, '
      'the rest of the card keeps its own tap', (tester) async {
    await pump(tester, [
      Positioned(
        left: 0,
        top: 0,
        child: target(
          _other,
          size: 300,
          child: Align(alignment: Alignment.center, child: target(_icon)),
        ),
      ),
    ]);

    await tester.tapAt(const Offset(165, 150));
    await tester.tapAt(const Offset(200, 150));
    expect(taps, ['$_icon', '$_other']);
  });

  testWidgets('a direct hit beats a small neighbour', (tester) async {
    await pump(tester, [
      Positioned(left: 100, top: 100, child: target(_icon)),
      Positioned(left: 118, top: 90, child: target(_other, size: 60)),
    ]);

    await tester.tapAt(const Offset(120, 108));
    expect(taps, ['$_other']);
  });

  testWidgets('a covered or disabled target takes nothing', (tester) async {
    await pump(tester, [
      Positioned(left: 100, top: 100, child: target(_icon)),
      const Positioned.fill(child: ColoredBox(color: Color(0xFF000000))),
      Positioned(left: 200, top: 100, child: target(_other, on: false)),
    ]);

    await tester.tapAt(const Offset(108, 108));
    await tester.tapAt(const Offset(90, 108));
    await tester.tapAt(const Offset(208, 108));
    expect(taps, isEmpty);
  });

  testWidgets('a press dims the target, and a quick tap is seen too', (
    tester,
  ) async {
    await pump(tester, [Positioned(left: 100, top: 100, child: target(_icon))]);
    expect(_opacityOf(tester, _icon), 1);

    final finger = await tester.startGesture(const Offset(108, 108));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacityOf(tester, _icon), lessThan(0.6));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, _icon), 1);

    await tester.tapAt(const Offset(108, 108));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacityOf(tester, _icon), lessThan(0.8));
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, _icon), 1);
  });

  testWidgets('pressing an inner target leaves the card around it alone', (
    tester,
  ) async {
    await pump(tester, [
      Positioned(
        left: 0,
        top: 0,
        child: target(
          _other,
          size: 300,
          child: Align(alignment: Alignment.center, child: target(_icon)),
        ),
      ),
    ]);

    final finger = await tester.startGesture(const Offset(150, 150));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacityOf(tester, _other), 1);
    expect(_opacityOf(tester, _icon), lessThan(0.6));
    await finger.up();
    await tester.pumpAndSettle();
    expect(taps, ['$_icon']);
  });

  testWidgets('an icon target says its label as a button', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TdTap(
          label: 'Back',
          onTap: () {},
          child: const SizedBox.square(dimension: 16),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Back')),
      isSemantics(label: 'Back', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('back closes an open sheet, then leaves the page', (
    tester,
  ) async {
    var open = true;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: const Text('home'),
        routes: {
          '/page': (_) => StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return TdSheetScope(
                open: open,
                onClose: () => update(() => open = false),
                child: Text(open ? 'sheet' : 'page'),
              );
            },
          ),
        },
      ),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/page');
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('with reduced motion the dim shows and clears at once', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(child: target(_icon)),
        ),
      ),
    );

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_icon)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(_opacityOf(tester, _icon), 0.55);
    expect(tester.binding.transientCallbackCount, 0);

    await finger.up();
    await tester.pump();
    expect(_opacityOf(tester, _icon), 1);
    expect(tester.binding.transientCallbackCount, 0);
    expect(taps, ['$_icon']);
  });

  testWidgets('with no tap only a control reads as a button, disabled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Future<void> pumpTap({required bool control}) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TdTap(
          onTap: null,
          control: control,
          child: const Text('Steps'),
        ),
      ),
    );

    await pumpTap(control: false);
    expect(
      tester.getSemantics(find.text('Steps')),
      isSemantics(label: 'Steps', isButton: false, hasEnabledState: false),
    );

    await pumpTap(control: true);
    expect(
      tester.getSemantics(find.text('Steps')),
      isSemantics(
        label: 'Steps',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });
}
