// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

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

/// The root of a loading frame: a screen reader says "Loading" once for the
/// whole frame, and still reaches a title or a button inside it. A root inside
/// another adds nothing.
///
/// A page that is already drawn and only waits for some of its figures keeps
/// its [TdLoading] and clears [loading] when they land, so the page below is
/// not built again from nothing.
class TdLoading extends StatelessWidget {
  const TdLoading({super.key, this.loading = true, required this.child});

  static const String label = 'Loading';

  /// False says nothing and leaves [child] as it is.
  final bool loading;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inside =
        context.dependOnInheritedWidgetOfExactType<_LoadingRoot>()?.loading ??
        false;
    final speaks = loading && !inside;
    return _LoadingRoot(
      loading: loading || inside,
      child: Semantics(
        container: speaks,
        explicitChildNodes: speaks,
        label: speaks ? label : null,
        child: child,
      ),
    );
  }
}

class _LoadingRoot extends InheritedWidget {
  const _LoadingRoot({required this.loading, required super.child});

  /// Whether this root or one above it is loading.
  final bool loading;

  @override
  bool updateShouldNotify(_LoadingRoot oldWidget) =>
      loading != oldWidget.loading;
}

/// One bar of a loading frame, drawn as a `skeletonizer` [Bone].
///
/// A [width] of null fills the width the parent gives. The bar is a still
/// fill that says nothing: wrap the frame it belongs to in [TdLoading].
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
    final fill =
        color ??
        switch (tone) {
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
