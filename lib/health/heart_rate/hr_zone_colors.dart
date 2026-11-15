import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

Color hrZoneColor(int zone) => switch (zone) {
  0 => HelioColors.hrZone0,
  1 => HelioColors.hrZone1,
  2 => HelioColors.hrZone2,
  3 => HelioColors.hrZone3,
  4 => HelioColors.tierCaution,
  _ => HelioColors.error,
};
