// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// The bottom of a tab: the live workout capsule last, then the nav.
///
/// The tab page passes its whole bottom, so the capsule sits above the nav
/// while a workout is live and the nav alone fills the space otherwise. The
/// capsule draws its own gap to the nav, because it draws nothing at all
/// without a live workout.
class TdTabBar extends StatelessWidget {
  const TdTabBar({super.key, required this.nav, this.capsule});

  final Widget nav;

  /// The live workout capsule, or null without a live workout.
  final Widget? capsule;

  @override
  Widget build(BuildContext context) {
    final live = capsule;
    if (live == null) return nav;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [live, nav],
    );
  }
}
