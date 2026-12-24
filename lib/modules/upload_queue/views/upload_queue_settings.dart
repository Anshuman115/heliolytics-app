// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';

/// One switch row in its own card.
class UploadQueueSetting extends StatelessWidget {
  const UploadQueueSetting({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(icon, size: 18, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          TdToggle(label: title, value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
