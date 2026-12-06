// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/design_system/components/components.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_dot', {
    for (final kind in DotKind.values) kind.name: () => TdDot(kind: kind),
  });

  penCaptureTests('dot', {
    'kind-good': () => const TdDot(kind: DotKind.good),
    'kind-fair': () => const Padding(
      padding: EdgeInsets.all(1),
      child: TdDot(kind: DotKind.fair),
    ),
    'kind-low': () => const TdDot(kind: DotKind.low),
    'kind-empty': () => const Padding(
      padding: EdgeInsets.all(0.75),
      child: TdDot(kind: DotKind.empty),
    ),
    'kind-today': () => const Padding(
      padding: EdgeInsets.all(5),
      child: TdDot(kind: DotKind.today),
    ),
    'kind-pending': () => const Padding(
      padding: EdgeInsets.all(1),
      child: TdDot(kind: DotKind.pending),
    ),
  });
}
