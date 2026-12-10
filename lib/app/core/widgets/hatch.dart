import 'package:flutter/material.dart';

void paintHatch(Canvas canvas, Size size, {required Color color, required double spacing}) {
  final paint = Paint()..color = color..strokeWidth = 2;
  for (double x = -size.height; x < size.width + size.height; x += spacing) {
    canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
  }
}
