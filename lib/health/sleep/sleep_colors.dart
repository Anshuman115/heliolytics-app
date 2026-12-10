import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';

int qualityTier(num pct) => pct < 50 ? 0 : pct < 75 ? 1 : 2;

Color qualityTierColor(num pct) => switch (qualityTier(pct)) {
  0 => HelioColors.recoveryLow,
  1 => HelioColors.recoveryMid,
  _ => HelioColors.optimalGreen,
};

extension SleepStageColor on SleepStageKind {
  Color get color => switch (this) {
    SleepStageKind.awake => HelioColors.sleepAwake,
    SleepStageKind.rem => HelioColors.sleepRem,
    SleepStageKind.light => HelioColors.sleepLight,
    SleepStageKind.deep => HelioColors.sleepDeep,
    SleepStageKind.unknown => HelioColors.textMuted,
  };
}
