import 'package:flutter/material.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';


extension ReadinessBandPresentation on ReadinessBand {
  Color get color => switch (this) {
    ReadinessBand.good => HelioColors.recoveryHigh,
    ReadinessBand.fair => HelioColors.recoveryMid,
    ReadinessBand.low => HelioColors.recoveryLow,
  };

  String get label => switch (this) {
    ReadinessBand.good => 'HIGH',
    ReadinessBand.fair => 'MODERATE',
    ReadinessBand.low => 'LOW',
  };

  String get explanation => switch (this) {
    ReadinessBand.good =>
      'Strong overnight baseline, ideal for a hard training session today.',
    ReadinessBand.fair =>
      'Recovery is moderate, keep training intensity steady and prioritize sleep tonight.',
    ReadinessBand.low =>
      'Recovery is low, keep training easy and make sleep the main focus tonight.',
  };

  String get guidance => switch (this) {
    ReadinessBand.good =>
      'Your overnight recovery is strong. Training load can be higher '
      'if your body feels aligned with the score.',
    ReadinessBand.low =>
      'Recovery is low today. Favor light movement and leave room for a '
      'stronger night of sleep.',
    ReadinessBand.fair => recoveryTrendGuidance,
  };

  (Color, String, String)? dailyInsight({int? recovery, double? hrv}) => switch (this) {
    ReadinessBand.good => (
      color,
      hrv == null ? 'Ready for a stronger day' : 'Strong overnight baseline',
      hrv == null
          ? 'Recovery is high. Use your current energy well, then check strain as the day builds.'
          : '${recovery == null ? 'Recovery is high' : 'Recovery is $recovery%'} '
            'with an overnight HRV of ${hrv.toStringAsFixed(1)} ms. Use that '
            'capacity well and check strain as the day builds.',
    ),
    ReadinessBand.low => (
      color,
      'Prioritize recovery today',
      'Your overnight recovery is low. Keep training easy and make sleep the main focus tonight.',
    ),
    ReadinessBand.fair => null,
  };
}

const recoveryTrendGuidance =
    'Recovery compares overnight signals with your own history. Use the '
    'trend, not one day, to guide training load.';
