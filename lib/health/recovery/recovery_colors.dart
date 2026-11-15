import 'package:flutter/material.dart';
import 'package:heliolytics/health/recovery/readiness_components.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

Color recoveryColorForBand(ReadinessBand? band) => switch (band) {
  ReadinessBand.good => HelioColors.recoveryHigh,
  ReadinessBand.fair => HelioColors.recoveryMid,
  ReadinessBand.low => HelioColors.recoveryLow,
  null => HelioColors.textMuted,
};
