// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/td_dot_digits.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';

/// A hero number: the plain text, or the same number drawn as dots when the
/// phone's number style says so.
///
/// The style starts Plain and comes from [NumberStyleStorage], so a change on
/// the Appearance screen redraws every hero without a restart. Units, captions
/// and missing-value dashes stay outside this widget; a value with no digit
/// stays plain text.
class TdBigNumber extends StatelessWidget {
  const TdBigNumber({
    super.key,
    required this.value,
    required this.style,
    this.semanticLabel,
    this.fit = false,
  });

  /// The number, e.g. `84`, `7,480`, `22:45` or `14.7`.
  final String value;

  /// The plain number's style: its size sets the dots' size and line box.
  final TextStyle style;

  /// The accessibility label; defaults to [value].
  final String? semanticLabel;

  /// Shrinks the number when its box is narrower than it, as on a narrow phone
  /// or at a larger text size.
  final bool fit;

  /// The share of the plain number's size one dot takes. OpenPencil draws a
  /// 9 px dot for the 86 px hero and a 7 px dot for the 64 px one, so the dot
  /// grid's height matches the plain digits' cap height.
  static const double _dotToFont = 0.1043;

  @override
  Widget build(BuildContext context) {
    final storage = Get.isRegistered<NumberStyleStorage>()
        ? Get.find<NumberStyleStorage>()
        : null;
    if (storage == null) {
      return _maybeFit(_number(context, dots: false));
    }
    return Obx(
      () => _maybeFit(
        _number(context, dots: storage.style.value == NumberStyle.dots),
      ),
    );
  }

  Widget _maybeFit(Widget child) => fit
      ? FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.bottomLeft,
          child: child,
        )
      : child;

  Widget _number(BuildContext context, {required bool dots}) {
    final child = dots && _hasDigit(value) ? _dots(context) : _plain();
    return Semantics(
      label: semanticLabel ?? value,
      excludeSemantics: true,
      child: child,
    );
  }

  Widget _plain() => Text(value, maxLines: 1, softWrap: false, style: style);

  Widget _dots(BuildContext context) {
    final baseSize = style.fontSize ?? 16;
    final scaler =
        MediaQuery.maybeOf(context)?.textScaler ?? TextScaler.noScaling;
    final fontSize = scaler.scale(baseSize);
    final lineHeight = fontSize * (style.height ?? 1);
    final dotSize = fontSize * _dotToFont;
    final color =
        style.color ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFF000000);
    return SizedBox(
      height: lineHeight,
      child: Align(
        alignment: Alignment.center,
        widthFactor: 1,
        child: TdDotDigits(digits: value, dotSize: dotSize, color: color),
      ),
    );
  }

  static bool _hasDigit(String value) {
    for (final rune in value.runes) {
      if (rune >= 0x30 && rune <= 0x39) return true;
    }
    return false;
  }
}
