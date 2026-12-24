// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// A 33 px settings row: an icon, a label, an optional value and, when [onTap]
/// is set, a chevron.
///
/// A 1 px top divider separates it from the row above; pass [first] for the
/// first row of a group.
class TdListRow extends StatelessWidget {
  const TdListRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.valueColor,
    this.valueWidget,
    this.valueDotColor,
    this.valueDotOutlined = false,
    this.first = false,
    this.onTap,
  });

  static const double _dividerWidth = 1;
  static const double _valueDotSize = 7;

  final IconData icon;
  final String label;
  final String? value;

  /// Overrides the value's colour; null keeps the muted body colour.
  final Color? valueColor;

  /// Replaces the value text with a widget, e.g. a status pill.
  final Widget? valueWidget;

  /// Draws a small dot before the value, e.g. a band's status colour.
  final Color? valueDotColor;

  /// Draws the value dot as OpenPencil's 2 px ring outside the 7 px box.
  final bool valueDotOutlined;

  final bool first;
  final VoidCallback? onTap;

  /// The 7 px status dot, filled or as OpenPencil's 2 px ring.
  Widget _valueDot(Color color) {
    if (!valueDotOutlined) {
      return Container(
        width: _valueDotSize,
        height: _valueDotSize,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
    }
    return SizedBox(
      width: _valueDotSize,
      height: _valueDotSize,
      child: OverflowBox(
        minWidth: _valueDotSize + TdSize.sp2,
        maxWidth: _valueDotSize + TdSize.sp2,
        minHeight: _valueDotSize + TdSize.sp2,
        maxHeight: _valueDotSize + TdSize.sp2,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: TdSize.sp2),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: SizedBox(
        width: double.infinity,
        height: 33,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Row(
                children: [
                  Icon(icon, size: 17, color: colors.acx),
                  const SizedBox(width: TdSize.sp10),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(width: TdSize.sp10),
                  const Spacer(),
                  const SizedBox(width: TdSize.sp10),
                  if (valueWidget != null) ...[
                    valueWidget!,
                    const SizedBox(width: TdSize.sp10),
                  ] else if (value != null) ...[
                    if (valueDotColor != null) ...[
                      _valueDot(valueDotColor!),
                      const SizedBox(width: TdSize.sp5),
                    ],
                    Text(
                      value!,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        color: valueColor ?? colors.mut,
                      ),
                    ),
                    if (onTap != null) const SizedBox(width: TdSize.sp10),
                  ],
                  if (onTap != null)
                    Icon(TdIcons.chevronRight, size: 14, color: colors.dim),
                ],
              ),
            ),
            if (!first)
              Positioned(
                top: -_dividerWidth / 2,
                left: 0,
                right: 0,
                height: _dividerWidth,
                child: ColoredBox(color: colors.line),
              ),
          ],
        ),
      ),
    );
  }
}
