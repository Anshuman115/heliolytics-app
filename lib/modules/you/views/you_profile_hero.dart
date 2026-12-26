// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_compact.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The You page hero: the avatar, the name and details, today's scores and
/// the edit entry. A profile with no name shows the add entry instead.
class YouProfileHero extends StatelessWidget {
  const YouProfileHero({super.key, required this.controller});

  final YouController controller;

  static const double _avatarSize = TdSize.sp40 + TdSize.sp6;
  static const double _editSize = TdSize.sp28;

  static Future<void> _openProfileEdit(YouController controller) async {
    await Get.toNamed<void>(Routes.profileEdit);
    await controller.retryProfile();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final empty = controller.profileEmpty;
    // A name not read yet is neither empty nor offered to be added.
    final loading = controller.profileLoading;
    // The scores take a line of their own when they would squeeze the name.
    final scoresBelow = !empty && youCompact(context);
    final identity = Row(
      spacing: TdSize.sp12,
      children: [
        _Avatar(name: empty ? null : controller.name),
        Expanded(
          child: loading
              ? const TdLoading(child: _LoadingName())
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    // A name a little too long shrinks instead of losing its end.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        empty
                            ? YouCopy.profileFallback
                            : YouCopy.shortName(controller.name!),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwBold,
                          height: TdSize.sp24 / TdSize.fsValue,
                          color: colors.bg,
                        ),
                      ),
                    ),
                    Text(
                      empty
                          ? YouCopy.addDetails
                          : YouCopy.identity(
                              age: controller.age,
                              heightCm: controller.heightCm,
                              weightKg: controller.weightKg,
                            ),
                      maxLines: scoresBelow || empty ? null : 1,
                      overflow: scoresBelow || empty
                          ? null
                          : TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        height: TdSize.sp14 / TdSize.fsCaption,
                        color: colors.dim,
                      ),
                    ),
                  ],
                ),
        ),
        if (!empty && !scoresBelow) _TodayScores(controller: controller),
        if (empty && !loading)
          TdPill(
            label: YouCopy.add,
            icon: TdIcons.plus,
            size: PillSize.action,
            onTap: () => _openProfileEdit(controller),
          )
        else if (!loading)
          _EditButton(onTap: () => _openProfileEdit(controller)),
      ],
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp12,
      ),
      color: colors.ink,
      child: scoresBelow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                identity,
                _TodayScores(controller: controller),
              ],
            )
          : identity,
    );
  }
}

/// The 46 px circle: the name's initials, or a question mark with no name.
class _LoadingName extends StatelessWidget {
  const _LoadingName();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: TdSize.sp6,
    children: [
      TdSkeleton(width: 120, height: TdSize.sp16, tone: SkeletonTone.muted),
      TdSkeleton(width: 80, height: TdSize.sp10, tone: SkeletonTone.muted),
    ],
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final empty = name == null;
    return Container(
      width: YouProfileHero._avatarSize,
      height: YouProfileHero._avatarSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: empty ? colors.well : colors.ac,
      ),
      child: Text(
        initials(name),
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsTitle,
          fontWeight: TdWeight.fwBold,
          color: empty ? colors.mut : colors.onac,
        ),
      ),
    );
  }
}

/// Today's recovery and sleep scores, or a bar where a score is missing.
class _TodayScores extends StatelessWidget {
  const _TodayScores({required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: TdSize.sp14,
      children: [
        _Score(value: controller.todayRecovery, label: YouCopy.recovery),
        _Score(value: controller.todaySleepScore, label: YouCopy.sleep),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.value, required this.label});

  final int? value;
  final String label;

  static const double _barWidth = TdSize.sp26;
  static const double _barHeight = TdSize.sp7;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp1,
      children: [
        if (value == null)
          Container(
            width: _barWidth,
            height: _barHeight,
            decoration: BoxDecoration(
              color: colors.dl,
              borderRadius: BorderRadius.circular(TdSize.rBarLg),
            ),
          )
        else
          Text(
            '$value',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwBold,
              height: 1,
              color: colors.bg,
            ),
          ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsMicro,
            fontWeight: TdWeight.fwBold,
            height: TdSize.sp10 / TdSize.fsMicro,
            letterSpacing: 1,
            color: colors.dim,
          ),
        ),
      ],
    );
  }
}

/// The small well tile that opens the profile editor.
class _EditButton extends StatelessWidget {
  const _EditButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      label: YouCopy.editProfile,
      onTap: onTap,
      child: Container(
        width: YouProfileHero._editSize,
        height: YouProfileHero._editSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Icon(TdIcons.pencil, size: TdSize.sp14, color: colors.ink),
      ),
    );
  }
}
