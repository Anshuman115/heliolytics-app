import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// Whether the phone enlarges text: a row then wraps its lines, which it keeps
/// to one at the normal size.
bool tdLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(TdSize.fsBody) > TdSize.fsBody;

/// The height a fixed [line] box needs for [fontSize] text: the box itself at
/// the normal size, and more as the phone enlarges text.
double tdScaledLine(
  BuildContext context, {
  required double line,
  required double fontSize,
}) {
  final scaled =
      line * MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
  return scaled > line ? scaled : line;
}

/// Whether text is so large that a word no longer fits beside an icon on a
/// narrow phone: a row then puts its icon above the text.
bool tdStackedText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(TdSize.fsBody) >=
    TdSize.fsBody * 1.5;
