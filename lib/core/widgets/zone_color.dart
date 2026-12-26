import 'package:flutter/painting.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// The colour of heart-rate zone [zone]; ink for a route point without one.
Color zoneColor(TdColors colors, int? zone) => switch (zone) {
  5 => colors.ac,
  4 => colors.dg,
  3 => colors.mut,
  2 => colors.dim,
  null => colors.ink,
  _ => colors.dl,
};

/// The colour of stress zone [index], from 0 for low to 2 for high.
Color stressZoneColor(TdColors colors, int index) {
  assert(index >= 0 && index < 3, 'No stress zone $index');
  return switch (index) {
    0 => colors.dl,
    1 => colors.df,
    2 => colors.ink,
    _ => throw RangeError.range(index, 0, 2, 'index'),
  };
}
