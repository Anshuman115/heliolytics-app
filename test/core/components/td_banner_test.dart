// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

const _banner = TdBanner(
  icon: TdIcons.cloud,
  title: 'Cloud API required',
  subtitle: 'Add URL and key',
  actionLabel: 'Set up',
);

void main() {
  componentGolden('td_banner', {
    'kind action': () => const SizedBox(width: 328, child: _banner),
  });

  openPencilCaptureTests('banner', {
    'kind-action': () => const SizedBox(width: 328, child: _banner),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 328, child: child)),
  );

  testWidgets('TdBanner fires onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(
        TdBanner(
          icon: TdIcons.cloud,
          title: 'Cloud API required',
          subtitle: 'Add URL and key',
          actionLabel: 'Set up',
          onAction: () => taps++,
        ),
      ),
    );

    await tester.tap(find.text('Set up'));

    expect(taps, 1);
  });

  testWidgets('the notice size draws the short edge strip', (tester) async {
    await tester.pumpWidget(
      app(
        const TdBanner(
          icon: TdIcons.batteryLow,
          title: 'Battery low',
          subtitle: '15% on the strap.',
          actionLabel: 'Battery',
          size: TdBannerSize.notice,
          actionAccent: true,
        ),
      ),
    );

    final td = tester.element(find.byType(TdBanner)).td;
    final title = tester.widget<Text>(find.text('Battery low'));
    expect(title.style?.fontSize, TdSize.fsLabel);
    final subtitle = tester.widget<Text>(find.text('15% on the strap.'));
    expect(subtitle.style?.fontSize, TdSize.fsCaption);
    final action = tester.widget<Text>(find.text('Battery'));
    expect(action.style?.fontSize, TdSize.fsSm);
    expect(action.style?.color, td.onac);
    final pill = tester.widget<Container>(
      find
          .ancestor(of: find.text('Battery'), matching: find.byType(Container))
          .first,
    );
    expect((pill.decoration! as BoxDecoration).color, td.ac);
  });

  testWidgets('TdBanner without onAction ignores taps', (tester) async {
    await tester.pumpWidget(app(_banner));

    await tester.tap(find.text('Set up'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('a compact banner is a 54 high strip with its action', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const TdBanner(
          icon: TdIcons.cloudOff,
          title: 'Your usual load failed',
          subtitle: 'All sports still work',
          actionLabel: 'Retry',
          size: TdBannerSize.compact,
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdBanner)).height, 54);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('the accent tone fills the strip and inverts the action', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const TdBanner(
          icon: TdIcons.triangleAlert,
          title: "Can't load trends",
          subtitle: 'Backend did not answer',
          actionLabel: 'Retry',
          size: TdBannerSize.problem,
          tone: TdBannerTone.accent,
          radius: TdSize.rCard,
        ),
      ),
    );

    final strip = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(TdBanner),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = strip.decoration! as BoxDecoration;
    expect(decoration.color, TdColors.lightOn.ac);
    expect(decoration.borderRadius, BorderRadius.circular(TdSize.rCard));
    expect(
      tester.widget<Text>(find.text('Retry')).style!.color,
      TdColors.lightOn.card,
    );
  });

  testWidgets('actionColor overrides the action label colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        TdBanner(
          icon: TdIcons.cloudOff,
          title: 'Saved on device',
          subtitle: 'Cloud save failed',
          actionLabel: 'Retry',
          actionColor: TdColors.lightOff.ac,
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('Retry')).style!.color,
      TdColors.lightOff.ac,
    );
  });

  testWidgets('a banner without an action draws no pill', (tester) async {
    await tester.pumpWidget(
      app(
        const TdBanner(
          icon: TdIcons.wifiOff,
          title: "You're offline",
          subtitle: 'Usual saved on this phone',
          size: TdBannerSize.compact,
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdBanner)).height, 54);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Set up'), findsNothing);
  });

  testWidgets('the problem card size draws the 66 px card', (tester) async {
    await tester.pumpWidget(
      app(
        const TdBanner(
          icon: TdIcons.shieldAlert,
          title: 'Key not saved',
          subtitle: "Couldn't save. Try again.",
          size: TdBannerSize.problemCard,
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdBanner)), const Size(328, 66));
    final box = tester.widget<Container>(find.byType(Container).first);
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(TdSize.r22));
    final title = tester.widget<Text>(find.text('Key not saved'));
    expect(title.style?.fontSize, TdSize.fsBodyLg);
    final subtitle = tester.widget<Text>(
      find.text("Couldn't save. Try again."),
    );
    expect(subtitle.style?.fontSize, TdSize.fsSm);
  });

  testWidgets('title and caption are one item, apart from the action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      app(
        TdBanner(
          icon: TdIcons.bluetooth,
          title: 'Strap disconnected',
          subtitle: 'Out of range',
          actionLabel: 'Retry',
          onAction: () {},
        ),
      ),
    );

    final text = tester.getSemantics(find.text('Out of range'));
    expect(
      text,
      isSemantics(
        label: 'Strap disconnected\nOut of range',
        isButton: false,
        hasTapAction: false,
      ),
    );
    final action = tester.getSemantics(find.text('Retry'));
    expect(action.id, isNot(text.id));
    expect(
      action,
      isSemantics(label: 'Retry', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('a banner tapped as a whole is one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      app(
        TdTap(
          onTap: () {},
          child: const TdBanner(
            icon: TdIcons.wifiOff,
            title: 'Strap disconnected',
            subtitle: 'Out of range',
          ),
        ),
      ),
    );

    final button = tester.getSemantics(find.text('Out of range'));
    expect(
      button,
      isSemantics(
        label: 'Strap disconnected\nOut of range',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(button.childrenCount, 0);
    semantics.dispose();
  });

  testWidgets('an action that cannot run is a disabled button', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(_banner));

    expect(
      tester.getSemantics(find.text('Set up')),
      isSemantics(
        label: 'Set up',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });
}
