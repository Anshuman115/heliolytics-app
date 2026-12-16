// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_copy.dart';

/// The usual activity card: the five levels as dots, the chosen one haloed.
class ProfileExtrasActivityCard extends StatelessWidget {
  const ProfileExtrasActivityCard({
    super.key,
    required this.level,
    required this.loading,
    required this.onSelect,
  });

  /// The chosen level, or null while none is chosen.
  final String? level;
  final bool loading;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final chosen = ProfileExtrasController.activityLevelOptions.indexOf(
      level ?? '',
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                ProfileExtrasCopy.activityCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (!loading)
                Text(
                  ProfileExtrasCopy.activityValue(level),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwBold,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
            ],
          ),
          Row(
            children: [
              for (final (index, value)
                  in ProfileExtrasController.activityLevelOptions.indexed)
                Expanded(
                  child: _LevelDot(
                    value: value,
                    selected: level == value,
                    // OpenPencil fills the levels before the chosen one, so the dots
                    // read as a scale rather than a list.
                    filled: level != null && index < chosen,
                    loading: loading,
                    onTap: () => onSelect(value),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LevelDot extends StatelessWidget {
  const _LevelDot({
    required this.value,
    required this.selected,
    required this.filled,
    required this.loading,
    required this.onTap,
  });

  final String value;
  final bool selected;
  final bool filled;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: loading ? null : onTap,
      child: Column(
        spacing: TdSize.sp6,
        children: [
          if (loading)
            Container(
              width: TdSize.sp20,
              height: TdSize.sp20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.well,
              ),
            )
          else
            TdDot(
              kind: selected
                  ? DotKind.today
                  : (filled ? DotKind.good : DotKind.empty),
            ),
          Text(
            ProfileExtrasCopy.levelWord(value),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: selected ? TdWeight.fwBold : TdWeight.fwRegular,
              color: selected ? colors.ink : colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}
