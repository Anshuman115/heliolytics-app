// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';

/// The six states of the 20 px day dot.
enum DotKind { good, fair, low, empty, today, pending }

/// The 30-day grid motif: a filled, ringed, haloed or hollow day dot.
class TdDot extends StatelessWidget {
  const TdDot({super.key, required this.kind});

  final DotKind kind;

  static const double _size = 20;
  static const double _haloSize = 28;
  static const double _haloInset = -4;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    if (kind == DotKind.today) {
      return SizedBox(
        width: _size,
        height: _size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: _haloInset,
              top: _haloInset,
              child: _circle(size: _haloSize, border: td.ac, strokeWidth: 2),
            ),
            _circle(size: _size, color: td.ac),
          ],
        ),
      );
    }
    return switch (kind) {
      DotKind.good => _circle(size: _size, color: td.dg),
      DotKind.fair => _circle(size: _size, border: td.df, strokeWidth: 2),
      DotKind.low => _circle(size: _size, color: td.dl),
      DotKind.empty => _circle(size: _size, border: td.dl, strokeWidth: 1.5),
      DotKind.pending => _circle(size: _size, border: td.acx, strokeWidth: 2),
      DotKind.today => throw StateError('handled above'),
    };
  }

  Widget _circle({
    required double size,
    Color? color,
    Color? border,
    double? strokeWidth,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: border == null
            ? null
            : Border.all(
                color: border,
                width: strokeWidth!,
                strokeAlign: BorderSide.strokeAlignCenter,
              ),
      ),
    );
  }
}
