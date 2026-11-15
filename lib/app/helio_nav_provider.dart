import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bottom-nav tabs, in display order. `HelioShell` maps each to its page.
enum HelioTab {
  home(Icons.home_outlined, 'Home'),
  health(Icons.favorite_border, 'Health'),
  activity(Icons.directions_run_outlined, 'Activity'),
  more(Icons.more_horiz, 'More');

  const HelioTab(this.icon, this.label);

  final IconData icon;
  final String label;
}

final helioNavProvider = StateProvider<HelioTab>((ref) => HelioTab.home);

void goToHelioTab(WidgetRef ref, HelioTab tab) =>
    ref.read(helioNavProvider.notifier).state = tab;
