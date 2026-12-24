// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// One Preferences group: the caps caption with its right-hand value, then
/// the segmented chips OpenPencil draws.
class PreferencesGroup extends StatelessWidget {
  const PreferencesGroup({
    super.key,
    required this.caption,
    required this.value,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final String caption;

  /// The group's right-hand caption, e.g. `cm · kg · km`.
  final String value;

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              caption,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                letterSpacing: TdSize.lsCaps,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
        Container(
          height: 44,
          padding: const EdgeInsets.all(TdSize.sp4),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rTile),
          ),
          child: Row(
            spacing: TdSize.sp4,
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: TdTap(
                    selected: i == selected,
                    onTap: () => onSelect(i),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == selected ? colors.ink : null,
                        borderRadius: BorderRadius.circular(TdSize.rMd),
                      ),
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsLabel,
                          fontWeight: TdWeight.fwBold,
                          color: i == selected ? colors.bg : colors.mut,
                          height: 17 / TdSize.fsLabel,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
