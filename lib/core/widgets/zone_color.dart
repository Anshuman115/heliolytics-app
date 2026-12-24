import 'package:flutter/painting.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// The colour of heart-rate zone [zone]; a missing zone draws like zone 1.
Color zoneColor(TdColors colors, int? zone) => switch (zone) {
  5 => colors.ac,
  4 => colors.dg,
  3 => colors.mut,
  2 => colors.dim,
  _ => colors.dl,
};
