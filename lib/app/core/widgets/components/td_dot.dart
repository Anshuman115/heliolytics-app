// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';

/// The six states of the 20 px day dot.
enum DotKind { good, fair, low, empty, today, pending }

/// The dot a readiness band draws: good filled, fair ringed, low haloed and
/// no band hollow.
DotKind dotKindForBand(ReadinessBand? band) => switch (band) {
  ReadinessBand.good => DotKind.good,
  ReadinessBand.fair => DotKind.fair,
  ReadinessBand.low => DotKind.low,
  null => DotKind.empty,
};

/// The 30-day grid motif: a filled, ringed, haloed or hollow day dot.
class TdDot extends StatelessWidget {
  const TdDot({super.key, required this.kind, this.size = 20});

  final DotKind kind;

  /// The dot's diameter; the legend draws 10 px keys of the same shapes.
  final double size;

  static const double _haloGap = 8;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    if (kind == DotKind.today) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -_haloGap / 2,
              top: -_haloGap / 2,
              child: _circle(
                size: size + _haloGap,
                border: td.ac,
                strokeWidth: 2,
              ),
            ),
            _circle(size: size, color: td.ac),
          ],
        ),
      );
    }
    return switch (kind) {
      DotKind.good => _circle(size: size, color: td.dg),
      DotKind.fair => _circle(size: size, border: td.df, strokeWidth: 2),
      DotKind.low => _circle(size: size, color: td.dl),
      DotKind.empty => _circle(size: size, border: td.dl, strokeWidth: 1.5),
      DotKind.pending => _circle(size: size, border: td.acx, strokeWidth: 2),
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
