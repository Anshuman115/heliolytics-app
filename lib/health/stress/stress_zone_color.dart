import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';

Color stressZoneColor(StressZone z) => stressGaugeColors[z.index];

/// Cool → warm sweep used by the gauge arc, in band order.
const stressGaugeColors = [
  Color(0xFF68B1E3),
  HelioColors.tierOptimal,
  HelioColors.tierCaution,
];
