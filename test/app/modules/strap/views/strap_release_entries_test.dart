// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/routes/release_hidden.dart';

import '../../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

Future<void> _pumpStrap(WidgetTester tester) async {
  StrapFixture(
    initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
    healthState: healthReady(reported: 85, choice: 85),
  ).put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const StrapView(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  const hidden = ['HR alerts', 'Off-body', 'Actions'];
  const kept = [
    'Battery',
    'Wear',
    'Manage',
    'Alarms \u00b7 Not read yet',
    'Phone alerts',
  ];

  testWidgets('a build outside debug draws no entry for the screens without '
      'a strap protocol', (tester) async {
    debugSetRelease(true);
    await _pumpStrap(tester);

    for (final label in hidden) {
      expect(find.text(label), findsNothing, reason: label);
    }
    for (final label in kept) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('a debug build draws every entry', (tester) async {
    await _pumpStrap(tester);

    for (final label in [...hidden, ...kept]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });
}
