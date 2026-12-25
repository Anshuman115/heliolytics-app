// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_copy.dart';

/// The usual activity card: the five levels, each with what it asks, the
/// chosen one haloed.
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
    final caption = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      color: colors.mut,
      letterSpacing: TdSize.lsCaps,
      height: 14 / TdSize.fsCaption,
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(ProfileExtrasCopy.activityCaption, style: caption),
              if (!loading)
                Text(
                  ProfileExtrasCopy.activityValue(level),
                  style: caption.copyWith(
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: 0,
                  ),
                ),
            ],
          ),
          for (final (index, value)
              in ProfileExtrasController.activityLevelOptions.indexed)
            _LevelRow(
              value: value,
              selected: level == value,
              // OpenPencil fills the levels before the chosen one, so the dots
              // read as a scale rather than a list.
              filled: level != null && index < chosen,
              loading: loading,
              onTap: () => onSelect(value),
            ),
        ],
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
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
    return TdTap(
      selected: selected,
      onTap: loading ? null : onTap,
      child: Row(
        spacing: TdSize.sp12,
        children: [
          SizedBox(
            width: TdSize.sp28,
            child: Center(
              child: loading
                  ? Container(
                      width: TdSize.sp20,
                      height: TdSize.sp20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.well,
                      ),
                    )
                  : TdDot(
                      kind: selected
                          ? DotKind.today
                          : (filled ? DotKind.good : DotKind.empty),
                    ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ProfileExtrasCopy.levelWord(value),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: selected
                        ? TdWeight.fwBold
                        : TdWeight.fwMedium,
                    color: selected ? colors.ink : colors.mut,
                  ),
                ),
                Text(
                  ProfileExtrasCopy.levelDetail(value),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
