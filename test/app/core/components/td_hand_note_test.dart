// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';

import '../support/component_harness.dart';

void main() {
  testWidgets('renders the line in the hand font', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(
          TdMode.light,
          TdDayState.on,
          const TdHandNote('all night, all right'),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('all night, all right'));
    expect(text.style?.fontFamily, TdFont.fontHand);
    expect(text.style?.fontSize, TdSize.fsHand);
  });

  testWidgets('compact uses the smaller OpenPencil note size', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(
          TdMode.light,
          TdDayState.on,
          const TdHandNote('five off', size: TdHandNoteSize.compact),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('five off'));
    expect(text.style?.fontFamily, TdFont.fontHand);
    expect(text.style?.fontSize, TdSize.fsValueLg);
    expect(text.style?.height, 26 / TdSize.fsValueLg);
  });

  testWidgets('heading uses the 26 px OpenPencil note size', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(
          TdMode.light,
          TdDayState.on,
          const TdHandNote('in range', size: TdHandNoteSize.h2),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('in range'));
    expect(text.style?.fontFamily, TdFont.fontHand);
    expect(text.style?.fontSize, TdSize.fsH2);
    expect(text.style?.height, 33 / TdSize.fsH2);
  });

  testWidgets('the card foot uses the 17 px note size', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(
          TdMode.light,
          TdDayState.on,
          const TdHandNote('catch up', size: TdHandNoteSize.title),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('catch up'));
    expect(text.style?.fontFamily, TdFont.fontHand);
    expect(text.style?.fontSize, TdSize.fsTitle);
    expect(text.style?.height, 21 / TdSize.fsTitle);
  });
}
