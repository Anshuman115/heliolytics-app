// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The 46 px toast Phone alert options draws above Save: a dark pill with a
/// centred accent icon and label. TdToast is taller and left-aligned, so
/// this page draws its own to match the frame.
class PhoneAlertToast extends StatelessWidget {
  const PhoneAlertToast({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.navon,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colors.ac),
          const SizedBox(width: TdSize.sp8),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: colors.ac,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}
