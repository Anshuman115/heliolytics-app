// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The Heliolytics symbol alone, or the horizontal wordmark (symbol and name).
enum BrandForm { symbol, wordmark }

/// Full colour (off-white and lime), or one flat colour for the theme.
enum BrandTone { color, mono }

/// The Heliolytics brand mark from the supplied brand pack (assets/branding/).
///
/// The variant follows the theme's brightness. Dark surfaces take the colour
/// mark, or the white mark in [BrandTone.mono]. Light surfaces always take the
/// black mark: the pack's light colour exports draw the off-white strokes on
/// off-white, so only the lime stroke would show.
class TdBrandMark extends StatelessWidget {
  const TdBrandMark({
    super.key,
    this.form = BrandForm.symbol,
    this.tone = BrandTone.color,
    this.height = 48,
  });

  final BrandForm form;
  final BrandTone tone;

  /// The mark's height; the width follows the form's aspect ratio.
  final double height;

  static const String semanticsLabel = 'Heliolytics';

  /// Width over height: the symbol's square box, the wordmark's 1180.7 by 190.
  static double aspectRatio(BrandForm form) => switch (form) {
    BrandForm.symbol => 1,
    BrandForm.wordmark => 1180.7 / 190,
  };

  /// The asset drawn for [form] and [tone] on a [surface] of that brightness.
  static String assetFor(BrandForm form, BrandTone tone, Brightness surface) {
    final variant = switch ((surface, tone)) {
      (Brightness.light, _) => '-black',
      (Brightness.dark, BrandTone.mono) => '-white',
      (Brightness.dark, BrandTone.color) => '',
    };
    return 'assets/branding/${form.name}$variant.svg';
  }

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetFor(form, tone, Theme.of(context).brightness),
      width: height * aspectRatio(form),
      height: height,
      fit: BoxFit.contain,
      semanticsLabel: semanticsLabel,
    );
  }
}
