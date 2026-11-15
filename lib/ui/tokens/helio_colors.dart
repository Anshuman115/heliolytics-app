import 'package:flutter/material.dart';

abstract final class HelioColors {
  static const canvas = Color(0xFF10171B);
  static const surface = Color(0xFF282E32);
  static const surfaceElevated = Color(0xFF343A3E);
  static const ringTrack = Color(0xFF374047);
  static const border = Color(0x0FFFFFFF);

  static const canvasTop = Color(0xFF293740);
  static const canvasMid = Color(0xFF172126);
  static const canvasBottom = Color(0xFF0C1216);
  static const canvasGlow = Color(0xFF5B8298);

  // Text
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFA4A9AD);
  static const textMuted = Color(0xFF70777C);

  // Recovery / readiness
  static const recoveryLow = Color(0xFFFF003C);
  static const recoveryMid = Color(0xFFFFD400);
  static const recoveryHigh = Color(0xFF00F000);

  // Sleep
  static const sleepBlue = Color(0xFF7FA8C2);
  static const sleepDeep = Color(0xFFE65BEA);
  static const sleepRem = Color(0xFFA94CE6);
  static const sleepLight = Color(0xFF9593E8);
  static const sleepAwake = Color(0xFFB6B7B9);

  // Strain / activity
  static const strainBlue = Color(0xFF009DE5);

  // Misc
  static const optimalGreen = Color(0xFF00E6A3);

  // Health-monitor verdict chips: in-range vs worth-a-look.
  static const tierOptimal = Color(0xFF16C784);
  static const tierCaution = Color(0xFFFF9F0A);
  static const error = Color(0xFFFF453A);
  static const stress = Color(0xFFFB923C);
  static const hrv = Color(0xFF2DD4BF);
  static const restingHr = Color(0xFFF87171);
  static const spo2 = Color(0xFF38BDF8);
  static const temperature = Color(0xFFFFB74D);
  static const readiness = Color(0xFFA78BFA);

  // HR Zones (zone palette, zone 0 = rest → zone 5 = max)
  static const hrZone0 = Color(0xFF636366);
  static const hrZone1 = Color(0xFF30D158);
  static const hrZone2 = Color(0xFF64D2FF);
  static const hrZone3 = Color(0xFFFFD60A);
}

