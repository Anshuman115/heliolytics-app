// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/main.dart';

import 'core/support/component_harness.dart';
import '../support/getx_test_helpers.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  final key = 'phone.${'a' * 64}';

  group('apiConfigOrNull', () {
    test('is the parsed config for a valid url and key', () {
      final config = apiConfigOrNull(
        url: 'https://api.example.com',
        key: key,
        demo: false,
      );

      expect(config?.apiKey, key);
    });

    test('is null when the url or the key is missing', () {
      expect(apiConfigOrNull(url: '', key: key, demo: false), isNull);
      expect(
        apiConfigOrNull(url: 'https://api.example.com', key: '', demo: false),
        isNull,
      );
    });

    test('is null when the key is not a phone key', () {
      expect(
        apiConfigOrNull(
          url: 'https://api.example.com',
          key: 'not a key',
          demo: false,
        ),
        isNull,
      );
    });

    test('is the placeholder in demo mode with no url', () {
      expect(apiConfigOrNull(url: '', key: '', demo: true), isNotNull);
    });
  });

  testWidgets('the missing config app names the fix', (tester) async {
    await tester.pumpWidget(const MissingConfigApp());
    await tester.pumpAndSettle();

    expect(
      find.text('Missing config.json: set API_URL and API_KEY'),
      findsOneWidget,
    );
  });
}
