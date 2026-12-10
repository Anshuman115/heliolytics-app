// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/widgets/components/td_toast.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_toast', {
    'kind plain': () => const SizedBox(
      width: 328,
      child: TdToast(icon: TdIcons.bluetoothOff, label: 'Strap not connected'),
    ),
  });

  penCaptureTests('toast', {
    'kind-plain': () => const SizedBox(
      width: 328,
      child: TdToast(icon: TdIcons.bluetoothOff, label: 'Strap not connected'),
    ),
  });
}
