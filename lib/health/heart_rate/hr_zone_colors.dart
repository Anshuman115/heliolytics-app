import 'package:flutter/material.dart';

Color hrZoneColor(int zone) => switch (zone) {
  0 => const Color(0xFF636366),
  1 => const Color(0xFF30D158),
  2 => const Color(0xFF64D2FF),
  3 => const Color(0xFFFFD60A),
  4 => const Color(0xFFFF9F0A),
  _ => const Color(0xFFFF453A),
};
