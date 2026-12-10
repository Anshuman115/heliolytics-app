// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/verdict.dart';

/// Maps a day's verdict to its tone: Push, Train and a missing verdict are on
/// days; Easy and Rest are off days.
TdDayState dayToneFor(Verdict? verdict) => switch (verdict) {
  Verdict.push || Verdict.train || null => TdDayState.on,
  Verdict.easy || Verdict.rest => TdDayState.off,
};

/// Applies one day's tone to everything below it, keeping the current
/// appearance mode and every other theme extension.
class DayTone extends StatelessWidget {
  const DayTone({super.key, required this.state, required this.child});

  final TdDayState state;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mode = theme.brightness == Brightness.dark
        ? TdMode.dark
        : TdMode.light;
    final colors = TdColors.of(mode, state);
    final extensions = Map<Object, ThemeExtension<dynamic>>.of(
      theme.extensions,
    );
    extensions[colors.type] = colors;
    return Theme(
      data: theme.copyWith(extensions: extensions.values),
      child: child,
    );
  }
}

extension TdThemeContext on BuildContext {
  TdColors get td => Theme.of(this).extension<TdColors>()!;
}
