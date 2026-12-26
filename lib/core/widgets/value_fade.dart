// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/td_motion.dart';

/// A summary figure that fades from its old value to its new one.
///
/// Only a changed [value] of the same [entity] fades: the first value, another
/// day's value and a rebuild with the same value are drawn at once. The new
/// value holds the space and is the only one a screen reader finds.
class ValueFade extends StatelessWidget {
  const ValueFade({
    super.key,
    required this.entity,
    required this.value,
    required this.child,
  });

  /// What the figure belongs to, e.g. the day's key.
  final Object entity;

  /// The formatted figure [child] draws.
  final Object value;

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    key: ValueKey(entity),
    duration: tdMotion(context, const Duration(milliseconds: 150)),
    switchInCurve: Curves.easeOut,
    switchOutCurve: Curves.easeOut,
    layoutBuilder: (current, previous) => Stack(
      clipBehavior: Clip.none,
      children: [
        for (final old in previous)
          Positioned(left: 0, top: 0, child: ExcludeSemantics(child: old)),
        ?current,
      ],
    ),
    child: KeyedSubtree(key: ValueKey(value), child: child),
  );
}
