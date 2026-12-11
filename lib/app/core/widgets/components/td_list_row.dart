// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// A 33 px settings row: an icon, a label, an optional value and a chevron.
///
/// A 1 px top divider separates it from the row above; pass [first] for the
/// first row of a group.
class TdListRow extends StatelessWidget {
  const TdListRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.valueDotColor,
    this.first = false,
    this.onTap,
  });

  static const double _dividerWidth = 1;
  static const double _valueDotSize = 7;

  final IconData icon;
  final String label;
  final String? value;

  /// Draws a small filled dot before the value, e.g. a band's status colour.
  final Color? valueDotColor;

  final bool first;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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
                  if (value != null) ...[
                    if (valueDotColor != null) ...[
                      Container(
                        width: _valueDotSize,
                        height: _valueDotSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: valueDotColor,
                        ),
                      ),
                      const SizedBox(width: TdSize.sp5),
                    ],
                    Text(
                      value!,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                      ),
                    ),
                    const SizedBox(width: TdSize.sp10),
                  ],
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
