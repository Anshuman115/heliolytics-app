// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/verdict.dart';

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

extension TdAccentOnInk on TdColors {
  /// The accent for a mark on an [ink] surface, such as a toast's icon. Ink is
  /// dark in light mode, where [ac] shows well, and cream in dark mode, where
  /// only the darker accent of light mode can be read.
  Color get acOnInk {
    if (ink.computeLuminance() < 0.5) return ac;
    return ac == TdColors.darkOff.ac
        ? TdColors.lightOff.acx
        : TdColors.lightOn.acx;
  }
}
