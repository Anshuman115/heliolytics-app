// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The fill a loading bar is drawn in.
enum SkeletonTone {
  /// The quiet well fill the loading cards draw.
  well,

  /// The `dl` fill of the Today and strap pages' loading rows.
  dl,

  /// The card fill, for a bar drawn on a well surface.
  card,

  /// The muted ink at 30 %, for the strap hero numbers.
  muted,
}

/// One bar of a loading frame, drawn as a `skeletonizer` [Bone].
///
/// A [width] of null fills the width the parent gives. The bar is a still
/// fill: the page decides whether its loading frame animates.
class TdSkeleton extends StatelessWidget {
  const TdSkeleton({
    super.key,
    this.width,
    this.height,
    this.radius = TdSize.rSm,
    this.tone = SkeletonTone.well,
    this.color,
  });

  final double? width;
  final double? height;
  final double radius;
  final SkeletonTone tone;

  /// Overrides the [tone]'s fill with a colour the page works out at run time.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final fill = color ?? switch (tone) {
      SkeletonTone.well => colors.well,
      SkeletonTone.dl => colors.dl,
      SkeletonTone.card => colors.card,
      SkeletonTone.muted => colors.mut.withValues(alpha: 0.3),
    };
    return Skeletonizer.zone(
      effect: SolidColorEffect(color: fill),
      child: Bone(
        width: width ?? double.infinity,
        height: height,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
