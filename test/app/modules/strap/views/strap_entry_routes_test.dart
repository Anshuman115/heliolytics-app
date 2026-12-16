// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('the Wake buzz entry on the Strap page opens Wake buzz', (
    tester,
  ) async {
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
        getPages: [
          GetPage<void>(
            name: Routes.sleepWakeBuzz,
            page: () => const Text('wake buzz page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Wake buzz'));
    await tester.tap(find.text('Wake buzz'));
    await tester.pumpAndSettle();
    expect(find.text('wake buzz page'), findsOneWidget);
  });
}
