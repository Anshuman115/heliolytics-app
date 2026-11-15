import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

Color qualityTierColor(num pct) {
  if (pct < 50) return HelioColors.recoveryLow;
  if (pct < 75) return HelioColors.recoveryMid;
  return HelioColors.optimalGreen;
}
