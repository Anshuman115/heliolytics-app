// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// A 42 x 26 switch with a 20 px knob.
///
/// A null [onChanged] leaves the switch looking the same but untappable.
class TdToggle extends StatelessWidget {
  const TdToggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.offTrack,
  });

  /// What a screen reader calls the switch: its row's title.
  final String label;

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// The track while off, for a row whose fill is the usual track's color.
  final Color? offTrack;

  static const Duration _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        enabled: onChanged != null,
        child: TdTap(
          label: label,
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: Container(
            width: 42,
            height: 26,
            padding: const EdgeInsets.all(TdSize.sp3),
            decoration: BoxDecoration(
              color: value ? td.ac : offTrack ?? td.well,
              borderRadius: BorderRadius.circular(TdSize.rToggle),
            ),
            child: AnimatedAlign(
              duration: _duration,
              curve: Curves.easeOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: TdSize.sp20,
                height: TdSize.sp20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? td.onac : td.dim,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
