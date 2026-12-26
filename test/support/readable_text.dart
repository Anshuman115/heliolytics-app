import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The WCAG contrast ratio of two opaque colours.
double contrastOf(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

/// The words on screen that a line break splits in the middle. A hyphen or a
/// dash is a fair place to break.
List<String> brokenWords() {
  final broken = <String>[];
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    for (final word in RegExp(r'[^\s\-–]+').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      if (boxes.any((box) => (box.top - boxes.first.top).abs() > 3)) {
        broken.add('"${word[0]}" in "$text"');
      }
    }
  }
  return broken;
}
