// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/ai_settings/bindings/ai_settings_binding.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_view.dart';
import 'package:heliolytics/modules/you/views/you_menu_card.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../modules/ai_settings/ai_settings_test_support.dart';
import '../modules/you/you_test_support.dart';
import '../support/ai_settings.dart';
import '../support/getx_test_helpers.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('the AI row opens the page, and leaving clears the key', (
    tester,
  ) async {
    final you = YouFixture.loaded().put();
    final page = AiPage(aiConfigured());
    Get
      ..put<AiSettingsService>(page.ai)
      ..put<ChatGptSignInService>(page.chatGpt)
      ..put<ConnectivityState>(page.connectivity);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(body: YouMenuCard(controller: you)),
          ),
          GetPage<void>(
            name: Routes.aiSettings,
            page: () => const AiSettingsView(),
            binding: AiSettingsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();
    expect(find.byType(AiSettingsView), findsOneWidget);

    final controller = Get.find<AiSettingsController>()
      ..change()
      ..setKey('sk-typed');
    Get.back<void>();
    await tester.pumpAndSettle();

    expect(find.byType(AiSettingsView), findsNothing);
    expect(controller.key.value, isEmpty);
  });
}
