// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_verdict', {
    for (final size in VerdictSize.values)
      size.name: () => TdVerdict(
        icon: TdIcons.arrowUpRight,
        label: 'Push',
        size: size,
      ),
  });

  openPencilCaptureTests('verdict', {
    'size-large': () => const SizedBox(
      width: 157,
      child: TdVerdict(icon: TdIcons.arrowUpRight, label: 'Push'),
    ),
    'size-small': () => const SizedBox(
      width: 78,
      child: TdVerdict(
        icon: TdIcons.arrowUpRight,
        label: 'Push',
        size: VerdictSize.small,
      ),
    ),
  });
}
