// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_brand_mark.dart';

import '../../support/component_harness.dart';

void main() {
  test('a light surface always takes the black mark', () {
    for (final form in BrandForm.values) {
      for (final tone in BrandTone.values) {
        expect(
          TdBrandMark.assetFor(form, tone, Brightness.light),
          endsWith('-black.svg'),
        );
      }
    }
  });

  test('a dark surface takes the colour mark, or white in mono', () {
    expect(
      TdBrandMark.assetFor(BrandForm.symbol, BrandTone.color, Brightness.dark),
      'assets/branding/symbol.svg',
    );
    expect(
      TdBrandMark.assetFor(
        BrandForm.wordmark,
        BrandTone.color,
        Brightness.dark,
      ),
      'assets/branding/wordmark.svg',
    );
    for (final form in BrandForm.values) {
      expect(
        TdBrandMark.assetFor(form, BrandTone.mono, Brightness.dark),
        endsWith('-white.svg'),
      );
    }
  });

  test('every variant is bundled', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final form in BrandForm.values) {
      for (final tone in BrandTone.values) {
        for (final surface in Brightness.values) {
          final asset = TdBrandMark.assetFor(form, tone, surface);
          expect((await rootBundle.load(asset)).lengthInBytes, isPositive);
        }
      }
    }
  });

  for (final mode in TdMode.values) {
    testWidgets('the wordmark keeps its aspect ratio in ${mode.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        themed(
          mode,
          TdDayState.on,
          const Center(
            child: TdBrandMark(form: BrandForm.wordmark, height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final size = tester.getSize(find.byType(TdBrandMark));
      expect(size.height, 40);
      expect(size.width, closeTo(40 * 1180.7 / 190, 0.01));
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.bySemanticsLabel('Heliolytics'), findsOneWidget);
    });
  }
}
