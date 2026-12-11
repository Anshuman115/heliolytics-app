// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';

/// The night's three tiles: time in bed, wakes and naps.
class NightSignals extends StatelessWidget {
  const NightSignals({super.key, required this.controller, this.missing = false});

  final NightController controller;

  /// Draws every value as an em dash on a night the strap was not worn.
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final dash = NightCopy.dash;
    final naps = controller.naps;
    String value(String? text) => missing ? dash : (text ?? dash);
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdSignal(
            label: NightCopy.inBed,
            value: value(NightCopy.duration(controller.inBedMins)),
          ),
        ),
        Expanded(
          child: TdSignal(
            label: NightCopy.wakes,
            value: value(controller.wakeEvents?.toString()),
          ),
        ),
        Expanded(
          child: TdSignal(
            label: NightCopy.naps,
            value: missing
                ? dash
                : (naps > 0 ? NightCopy.count(naps) : NightCopy.none),
          ),
        ),
      ],
    );
  }
}
