// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_copy.dart';

/// The Profile extras hero: the state's word, its chip and the line under it.
///
/// A pregnancy pauses the VO2 max estimate, so its word wins over the level.
/// The loading and failed states swap the word for Pen's 200x50 skeleton.
class ProfileExtrasHeroPanel extends StatelessWidget {
  const ProfileExtrasHeroPanel({
    super.key,
    required this.state,
    required this.hero,
    required this.level,
    required this.dirty,
  });

  final ProfileExtrasState state;
  final ProfileExtrasHero hero;
  final String? level;
  final bool dirty;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading =
        state == ProfileExtrasState.loading ||
        state == ProfileExtrasState.failed;
    final word = loading ? '' : ProfileExtrasCopy.heroWord(hero, level);
    final chip = loading
        ? null
        : ProfileExtrasCopy.heroChip(
            state: state,
            hero: hero,
            dirty: dirty,
            hasLevel: level != null,
          );
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: loading ? 50 : 62,
            child: loading
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 200,
                      height: 50,
                      decoration: BoxDecoration(
                        color: colors.well,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      ),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp10,
                    children: [
                      Flexible(
                        child: Text(
                          word,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsNum62,
                            fontWeight: TdWeight.fwBold,
                            color: hero == ProfileExtrasHero.notSet
                                ? colors.dim
                                : colors.ink,
                            letterSpacing: -1.5,
                            height: 1,
                          ),
                        ),
                      ),
                      if (chip != null)
                        TdPill(
                          label: chip,
                          tone: PillTone.well,
                          size: PillSize.compact,
                        ),
                    ],
                  ),
          ),
          Text(
            ProfileExtrasCopy.heroSub(state: state, hero: hero, level: level),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}
