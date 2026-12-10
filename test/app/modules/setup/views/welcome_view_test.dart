// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/views/welcome_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('shows the baseline promise, 30 empty dots and the signals', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    Get.put(services.create());

    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const WelcomeView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HELIO'), findsOneWidget);
    expect(find.text('SETUP'), findsOneWidget);
    expect(find.text('Your baseline'), findsOneWidget);
    expect(find.text('starts here'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('nights'), findsOneWidget);
    expect(find.text('to your baseline'), findsOneWidget);
    expect(find.byType(TdDot), findsNWidgets(30));
    expect(find.text('one sync a day'), findsOneWidget);
    expect(find.text('A GOOD DAY'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('Load'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.byType(TdButton), findsOneWidget);
  });
}
