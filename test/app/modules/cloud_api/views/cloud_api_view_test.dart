// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_skeleton.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../cloud_api_test_support.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _pump(WidgetTester tester, CloudApiFixture fixture) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const CloudApiView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TdButton _button(WidgetTester tester, String label) =>
    tester.widget<TdButton>(find.widgetWithText(TdButton, label));

void main() {
  setUpAll(_loadAppFonts);
  setUpAll(registerCloudApiFallbacks);
  tearDown(resetGetx);

  testWidgets('loading draws the skeleton and two disabled buttons', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.loading());

    expect(find.text(CloudApiCopy.loadingTitle), findsOneWidget);
    expect(find.byType(CloudApiSkeleton), findsOneWidget);
    expect(find.text(CloudApiCopy.notTested), findsNothing);
    expect(find.text(CloudApiCopy.testConnection), findsOneWidget);
    expect(_button(tester, CloudApiCopy.testConnection).disabled, isTrue);
    expect(_button(tester, CloudApiCopy.save).disabled, isTrue);
  });

  testWidgets('a failed load shows the message, note and Try again', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.loadFailed());

    expect(find.text(CloudApiCopy.noSettings), findsOneWidget);
    expect(find.text(CloudApiCopy.loadFailed), findsOneWidget);
    expect(find.text(CloudApiCopy.noteCheckConnection), findsOneWidget);
    expect(find.text(CloudApiCopy.tryAgain), findsOneWidget);
    expect(find.text(CloudApiCopy.testConnection), findsNothing);
    expect(find.text(CloudApiCopy.save), findsNothing);
  });

  testWidgets('stored values show masked and not tested', (tester) async {
    await _pump(tester, CloudApiFixture.filled());

    expect(find.text(CloudApiCopy.hero), findsOneWidget);
    expect(find.text(CloudApiCopy.noteOwnServer), findsOneWidget);
    expect(find.text(CloudApiCopy.baseUrlCaption), findsOneWidget);
    expect(find.text(CloudApiCopy.phoneKeyCaption), findsOneWidget);
    expect(find.text(cloudApiStoredUrl), findsOneWidget);
    expect(find.text(CloudApiCopy.maskKey(cloudApiStoredKey)), findsOneWidget);
    expect(find.text(CloudApiCopy.notTested), findsOneWidget);
    expect(_button(tester, CloudApiCopy.testConnection).disabled, isFalse);
    expect(_button(tester, CloudApiCopy.save).disabled, isFalse);
  });

  testWidgets('a rejected key shows the key message under the field', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.keyInvalid());

    expect(find.text(CloudApiCopy.keyIssue), findsOneWidget);
    expect(find.text(CloudApiCopy.urlIssue), findsNothing);
    expect(find.text(CloudApiCopy.notTested), findsOneWidget);
  });

  testWidgets('a rejected origin shows the URL message under the field', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.urlInvalid());

    expect(find.text(CloudApiCopy.urlIssue), findsOneWidget);
    expect(find.text(CloudApiCopy.keyIssue), findsNothing);
    expect(find.text('api.heliolytics.app'), findsOneWidget);
  });

  testWidgets('a probe in flight shows Contacting server and Testing', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.testing());

    expect(find.text(CloudApiCopy.contactingServer), findsOneWidget);
    expect(find.text(CloudApiCopy.testing), findsOneWidget);
    expect(find.text(CloudApiCopy.save), findsOneWidget);
  });

  testWidgets('a connected probe shows the round trip', (tester) async {
    await _pump(tester, CloudApiFixture.connected());

    expect(find.text(CloudApiCopy.connected), findsOneWidget);
    expect(find.text('128 ms'), findsOneWidget);
  });

  testWidgets('a failed probe says No answer and where to look', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.testFailed());

    expect(find.text(CloudApiCopy.noAnswer), findsOneWidget);
    expect(find.text(CloudApiCopy.checkUrlAndKey), findsOneWidget);
  });

  testWidgets('a save in flight says Saving and keeps Connected', (
    tester,
  ) async {
    await _pump(tester, CloudApiFixture.saving());

    expect(find.text(CloudApiCopy.saving), findsOneWidget);
    expect(find.text(CloudApiCopy.connected), findsOneWidget);
  });

  testWidgets('a finished save shows the saved toast', (tester) async {
    await _pump(tester, CloudApiFixture.saved());

    expect(find.byType(TdToast), findsOneWidget);
    expect(find.text(CloudApiCopy.savedToast), findsOneWidget);
    expect(find.text(CloudApiCopy.connected), findsOneWidget);
  });

  testWidgets('a failed save shows the error toast over the form', (
    tester,
  ) async {
    final fixture = CloudApiFixture.saveFailed();
    await _pump(tester, fixture);

    expect(find.byType(TdToast), findsOneWidget);
    expect(find.text(CloudApiCopy.saveFailedToast), findsOneWidget);
    expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
    expect(fixture.controller.saveStatus.value, CloudApiSaveStatus.failed);
    expect(find.text(CloudApiCopy.testConnection), findsOneWidget);
    expect(find.text('https://api.heliolytics.dev'), findsOneWidget);
  });

  testWidgets('typing an origin clears the shown test result', (tester) async {
    final fixture = CloudApiFixture.connected();
    await _pump(tester, fixture);
    expect(find.text(CloudApiCopy.connected), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'https://api.example.app');
    await tester.pump();

    expect(fixture.controller.url.value, 'https://api.example.app');
    expect(find.text(CloudApiCopy.notTested), findsOneWidget);
    expect(find.text('128 ms'), findsNothing);
  });

  testWidgets('the eye reveals the key and swaps its icon', (tester) async {
    await _pump(tester, CloudApiFixture.filled());
    expect(find.byIcon(TdIcons.eye), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.eye));
    await tester.pump();

    expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);
    expect(find.text(cloudApiStoredKey), findsOneWidget);
    expect(find.text(CloudApiCopy.maskKey(cloudApiStoredKey)), findsNothing);
  });
}
