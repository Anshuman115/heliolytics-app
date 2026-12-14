// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_parts.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
import '../zepp_sign_in_test_support.dart';

Future<void> _loadAppFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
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

/// What the page that opened Zepp sign-in received, and how often it popped.
class _Opener {
  bool answered = false;
  String? result;
}

/// Opens the sign-in page from a start page, as the Auth key page does.
Future<_Opener> _pump(
  WidgetTester tester,
  ZeppSignInFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put(email: '', password: false);
  final opener = _Opener();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(mode, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      initialRoute: '/start',
      getPages: [
        GetPage<void>(
          name: '/start',
          page: () => Scaffold(
            body: TextButton(
              onPressed: () async {
                opener.result = await Get.toNamed<String>(Routes.zeppSignIn);
                opener.answered = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
        GetPage<void>(
          name: Routes.zeppSignIn,
          page: () => const ZeppSignInView(),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return opener;
}

Future<void> _type(
  WidgetTester tester, {
  String email = zeppEmail,
  String password = zeppPassword,
}) async {
  await tester.enterText(find.byKey(ZeppFormCard.emailKey), email);
  await tester.enterText(find.byKey(ZeppFormCard.passwordKey), password);
  await tester.pump();
}

bool _disabled(WidgetTester tester, Key key) =>
    tester.widget<TdButton>(find.byKey(key)).disabled;

String _passwordText(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(ZeppFormCard.passwordKey))
    .controller!
    .text;

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    group('Zepp sign-in, ${mode.name}', () {
      testWidgets('00 email and password: the form with Sign in disabled', (
        tester,
      ) async {
        await _pump(tester, ZeppSignInFixture(), mode: mode);

        expect(find.text(ZeppSignInCopy.title), findsOneWidget);
        expect(find.text('Zepp'), findsOneWidget);
        expect(find.text(ZeppSignInCopy.chipForm), findsOneWidget);
        expect(find.text(ZeppSignInCopy.emailCaption), findsOneWidget);
        expect(find.text(ZeppSignInCopy.passwordCaption), findsOneWidget);
        expect(find.text(ZeppSignInCopy.emailOnly), findsOneWidget);
        expect(find.text(ZeppSignInCopy.signIn), findsOneWidget);
        expect(find.text(ZeppSignInCopy.passwordFooter), findsOneWidget);
        expect(_disabled(tester, ZeppSignInView.signInKey), isTrue);
        expect(
          tester
              .widget<TextField>(find.byKey(ZeppFormCard.passwordKey))
              .obscureText,
          isTrue,
        );
        expect(find.byType(TdBanner), findsNothing);
      });

      testWidgets('01 signing in: fields held, button busy, footer says why', (
        tester,
      ) async {
        final fixture = ZeppSignInFixture()..pending();
        await _pump(tester, fixture, mode: mode);
        await _type(tester);

        await tester.tap(find.byKey(ZeppSignInView.signInKey));
        await tester.pump();

        expect(find.text(ZeppSignInCopy.chipSigningIn), findsOneWidget);
        expect(find.text(ZeppSignInCopy.signingIn), findsOneWidget);
        expect(find.text(ZeppSignInCopy.finding), findsOneWidget);
        expect(find.text(ZeppSignInCopy.passwordFooter), findsNothing);
        expect(
          tester.widget<TextField>(find.byKey(ZeppFormCard.emailKey)).enabled,
          isFalse,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(ZeppFormCard.passwordKey))
              .enabled,
          isFalse,
        );
      });

      testWidgets('02 found: the strap, its address and the masked key', (
        tester,
      ) async {
        final fixture = ZeppSignInFixture()..returns(keyedAccount);
        await _pump(tester, fixture, mode: mode);
        await _type(tester);

        await tester.tap(find.byKey(ZeppSignInView.signInKey));
        await tester.pumpAndSettle();

        expect(find.text('Found'), findsOneWidget);
        expect(find.text('Helio strap'), findsOneWidget);
        expect(find.text(ZeppSignInCopy.address), findsOneWidget);
        expect(find.text(zeppMac), findsOneWidget);
        expect(find.text(ZeppSignInCopy.authKey), findsOneWidget);
        expect(
          find.text('\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022a3f2'),
          findsOneWidget,
        );
        expect(find.byIcon(TdIcons.eye), findsOneWidget);
        expect(find.text(ZeppSignInCopy.useKey), findsOneWidget);
        expect(find.text(ZeppSignInCopy.useAnotherAccount), findsOneWidget);
        expect(find.byKey(ZeppFormCard.passwordKey), findsNothing);
        expect(find.text(zeppKey), findsNothing);
      });

      testWidgets(
        '03 wrong password: the outline, the line and Sign in again',
        (tester) async {
          final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
          await _pump(tester, fixture, mode: mode);
          await _type(tester);

          await tester.tap(find.byKey(ZeppSignInView.signInKey));
          await tester.pumpAndSettle();

          expect(find.text(ZeppSignInCopy.chipWrongPassword), findsOneWidget);
          expect(find.text(ZeppSignInCopy.wrongPassword), findsOneWidget);
          expect(find.text(ZeppSignInCopy.signInAgain), findsOneWidget);
          expect(find.text(ZeppSignInCopy.passwordFooter), findsOneWidget);
          expect(find.text(ZeppSignInCopy.emailOnly), findsOneWidget);
          expect(_passwordText(tester), zeppPassword);
          expect(find.byType(TdBanner), findsNothing);
        },
      );

      testWidgets('04 no connection: the banner, Retry and Try again', (
        tester,
      ) async {
        final fixture = ZeppSignInFixture()..fails(const ZeppNoConnection());
        await _pump(tester, fixture, mode: mode);
        await _type(tester);

        await tester.tap(find.byKey(ZeppSignInView.signInKey));
        await tester.pumpAndSettle();

        expect(find.text(ZeppSignInCopy.offlineTitle), findsOneWidget);
        expect(find.text(ZeppSignInCopy.offlineSubtitle), findsOneWidget);
        expect(find.text(ZeppSignInCopy.retry), findsOneWidget);
        expect(find.text(ZeppSignInCopy.chipOffline), findsOneWidget);
        expect(find.text(ZeppSignInCopy.tryAgain), findsOneWidget);
        expect(find.text(ZeppSignInCopy.passwordFooter), findsOneWidget);
        expect(_passwordText(tester), zeppPassword);
      });

      testWidgets('08 no strap: the empty card and the two ways out', (
        tester,
      ) async {
        final fixture = ZeppSignInFixture()..returns(noStrapAccount);
        await _pump(tester, fixture, mode: mode);
        await _type(tester);

        await tester.tap(find.byKey(ZeppSignInView.signInKey));
        await tester.pumpAndSettle();

        expect(find.text('None'), findsOneWidget);
        expect(find.text(ZeppSignInCopy.chipNoStrap), findsOneWidget);
        expect(find.text(ZeppSignInCopy.noStrapLine), findsOneWidget);
        expect(find.text(ZeppSignInCopy.useAnotherAccount), findsOneWidget);
        expect(find.text(ZeppSignInCopy.enterByHand), findsOneWidget);
        expect(find.text(ZeppSignInCopy.linkFirst), findsOneWidget);
      });

      testWidgets('09 no key: the address and Not on account', (tester) async {
        final fixture = ZeppSignInFixture()..returns(noKeyAccount);
        await _pump(tester, fixture, mode: mode);
        await _type(tester);

        await tester.tap(find.byKey(ZeppSignInView.signInKey));
        await tester.pumpAndSettle();

        expect(find.text('No key'), findsOneWidget);
        expect(find.text(ZeppSignInCopy.chipNoKey), findsOneWidget);
        expect(find.text(zeppMac), findsOneWidget);
        expect(find.text(ZeppSignInCopy.notOnAccount), findsOneWidget);
        expect(find.text(ZeppSignInCopy.useAnotherAccount), findsOneWidget);
        expect(find.text(ZeppSignInCopy.useKey), findsNothing);
        expect(find.text(ZeppSignInCopy.checkLinked), findsOneWidget);
      });
    });
  }

  group('controls', () {
    testWidgets('Sign in turns on once both fields have text', (tester) async {
      await _pump(tester, ZeppSignInFixture());

      await tester.enterText(find.byKey(ZeppFormCard.emailKey), zeppEmail);
      await tester.pump();
      expect(_disabled(tester, ZeppSignInView.signInKey), isTrue);

      await tester.enterText(find.byKey(ZeppFormCard.passwordKey), 'x');
      await tester.pump();
      expect(_disabled(tester, ZeppSignInView.signInKey), isFalse);
    });

    testWidgets('Sign in sends the email and the password once', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      await _pump(tester, fixture);
      await _type(tester);

      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      verify(
        () => fixture.zepp.signIn(email: zeppEmail, password: zeppPassword),
      ).called(1);
    });

    testWidgets('a second tap on Sign in while it runs sends nothing', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      await _pump(tester, fixture);
      await _type(tester);

      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pump();
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pump();
      reply.complete(keyedAccount);
      await tester.pumpAndSettle();

      expect(fixture.signIns, 1);
    });

    testWidgets('the password field submits like Sign in, once', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      await _pump(tester, fixture);
      await _type(tester);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(fixture.signIns, 1);
    });

    testWidgets('the eye shows and hides the password', (tester) async {
      await _pump(tester, ZeppSignInFixture());
      await _type(tester);

      await tester.tap(find.byKey(ZeppFormCard.eyeKey));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(ZeppFormCard.passwordKey))
            .obscureText,
        isFalse,
      );

      await tester.tap(find.byKey(ZeppFormCard.eyeKey));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(ZeppFormCard.passwordKey))
            .obscureText,
        isTrue,
      );
    });

    testWidgets('Sign in again sends the same email and password once', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      fixture.returns(keyedAccount);
      await tester.tap(find.text(ZeppSignInCopy.signInAgain));
      await tester.pumpAndSettle();

      verify(
        () => fixture.zepp.signIn(email: zeppEmail, password: zeppPassword),
      ).called(2);
      expect(find.text('Found'), findsOneWidget);
    });

    testWidgets('Retry and Try again each send one request', (tester) async {
      final fixture = ZeppSignInFixture()..fails(const ZeppNoConnection());
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.tap(find.text(ZeppSignInCopy.retry));
      await tester.pumpAndSettle();
      expect(fixture.signIns, 2);

      await tester.tap(find.text(ZeppSignInCopy.tryAgain));
      await tester.pumpAndSettle();
      expect(fixture.signIns, 3);
    });

    testWidgets('a double tap on Retry while it runs sends one request', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..fails(const ZeppNoConnection());
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      final reply = fixture.pending();
      await tester.tap(find.text(ZeppSignInCopy.retry));
      await tester.tap(find.text(ZeppSignInCopy.retry), warnIfMissed: false);
      await tester.pump();
      reply.complete(keyedAccount);
      await tester.pumpAndSettle();

      expect(fixture.signIns, 2);
    });

    testWidgets('editing a field after a failure clears the failure', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(ZeppFormCard.passwordKey), 'other');
      await tester.pump();

      expect(find.text(ZeppSignInCopy.wrongPassword), findsNothing);
      expect(find.text(ZeppSignInCopy.signIn), findsOneWidget);
    });

    testWidgets('the eye in the found card shows the whole key', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ZeppDetailsCard.eyeKey));
      await tester.pump();

      expect(find.text(zeppKey), findsOneWidget);
      expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);

      await tester.tap(find.byKey(ZeppDetailsCard.eyeKey));
      await tester.pump();
      expect(find.text(zeppKey), findsNothing);
    });

    testWidgets('Pair this strap returns the key once', (tester) async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final opener = await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ZeppSignInView.useKeyKey));
      await tester.tap(
        find.byKey(ZeppSignInView.useKeyKey),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(opener.answered, isTrue);
      expect(opener.result, zeppKey);
      expect(find.text('open'), findsOneWidget);
      expect(Get.currentRoute, '/start');
    });

    testWidgets('Use another account returns to an empty form', (tester) async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ZeppSignInView.anotherAccountKey));
      await tester.pumpAndSettle();

      expect(find.text(ZeppSignInCopy.chipForm), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(ZeppFormCard.emailKey))
            .controller!
            .text,
        isEmpty,
      );
      expect(_passwordText(tester), isEmpty);
      expect(_disabled(tester, ZeppSignInView.signInKey), isTrue);
    });

    testWidgets('Enter key by hand leaves with no key, once', (tester) async {
      final fixture = ZeppSignInFixture()..returns(noStrapAccount);
      final opener = await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ZeppSignInView.byHandKey));
      await tester.tap(
        find.byKey(ZeppSignInView.byHandKey),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(opener.answered, isTrue);
      expect(opener.result, isNull);
      expect(Get.currentRoute, '/start');
    });

    testWidgets('close leaves with no key, once', (tester) async {
      final opener = await _pump(tester, ZeppSignInFixture());

      await tester.tap(find.byIcon(TdIcons.x));
      await tester.tap(find.byIcon(TdIcons.x), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(opener.answered, isTrue);
      expect(opener.result, isNull);
      expect(Get.currentRoute, '/start');
    });

    testWidgets('a reply after close changes nothing and breaks nothing', (
      tester,
    ) async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final opener = await _pump(tester, fixture);
      await _type(tester);
      await tester.tap(find.byKey(ZeppSignInView.signInKey));
      await tester.pump();

      await tester.tap(find.byIcon(TdIcons.x));
      await tester.pumpAndSettle();
      reply.complete(keyedAccount);
      await tester.pumpAndSettle();

      expect(opener.result, isNull);
      expect(Get.currentRoute, '/start');
    });
  });
}
