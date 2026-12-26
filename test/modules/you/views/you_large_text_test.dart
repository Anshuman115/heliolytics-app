// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/modules/you/views/you_copy.dart';
import 'package:heliolytics/modules/you/views/you_strap_card.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';

import '../../../support/large_text.dart';
import '../you_test_support.dart';

Widget _page(YouFixture fixture) {
  fixture.put();
  return const YouView();
}

final Map<String, Widget Function()> youPages = {
  'loaded': () => _page(YouFixture.loaded()),
  'key-rejected': () => _page(YouFixture(keyRejected: true)),
  'not-loaded': () => _page(YouFixture(deviceFails: true, normalFails: true)),
  'profile-empty': () => _page(YouFixture.profileEmpty()),
  'no-records': () => _page(YouFixture.noRecords()),
  'records-loading': () => _page(YouFixture.recordsLoading()),
  'records-error': () => _page(YouFixture.recordsError()),
  'band-setup': () => _page(YouFixture.bandSetup()),
  'offline': () => _page(YouFixture.offline()),
};

/// Whether every word of [text] fits its line.
void _expectWhole(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  expect(
    paragraph.getMinIntrinsicWidth(double.infinity),
    lessThanOrEqualTo(paragraph.size.width + 0.01),
    reason: text,
  );
}

void main() {
  largeTextTests(youPages);

  testWidgets('doubled text breaks no word of the strap row or records', (
    tester,
  ) async {
    await pumpAtTextScale(
      tester,
      youPages['records-error']!(),
      width: 320,
      scale: 2,
    );
    _expectWhole(tester, YouCopy.recordsUnavailable);
    final name = find.descendant(
      of: find.byType(YouStrapCard),
      matching: find.textContaining('..'),
    );
    _expectWhole(tester, tester.widget<Text>(name).data!);
  });
}
