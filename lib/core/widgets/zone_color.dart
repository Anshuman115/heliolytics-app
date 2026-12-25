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
