// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// A 42 x 26 switch with a 20 px knob.
///
/// A null [onChanged] locks the switch: it keeps its value, dimmed, and takes
/// no tap.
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
  static const double _lockedOpacity = 0.4;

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
          child: Opacity(
            opacity: onChanged == null ? _lockedOpacity : 1,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value ? 1 : 0),
              duration: tdMotion(context, _duration),
              curve: Curves.easeOut,
              builder: (context, on, _) => Container(
                width: 42,
                height: 26,
                padding: const EdgeInsets.all(TdSize.sp3),
                alignment: Alignment(on * 2 - 1, 0),
                decoration: BoxDecoration(
                  color: Color.lerp(offTrack ?? td.well, td.ac, on),
                  borderRadius: BorderRadius.circular(TdSize.rToggle),
                ),
                child: Container(
                  width: TdSize.sp20,
                  height: TdSize.sp20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.lerp(td.dim, td.onac, on),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
