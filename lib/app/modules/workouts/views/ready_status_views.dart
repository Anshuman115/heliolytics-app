// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_count_dots.dart';

/// The first-loading card: the goal caption and grey bars where the numbers go.
class ReadyLoadingPlans extends StatelessWidget {
  const ReadyLoadingPlans({super.key, required this.caption});

  final String caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      height: 220,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(caption, style: _captionStyle(colors)),
                Text(ReadyCopy.loadingPlans, style: _subStyle(colors)),
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          Container(
            width: 150,
            height: 80,
            alignment: Alignment.centerLeft,
            child: Container(
              width: 150,
              height: 80,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rSm),
              ),
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: 14,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                for (var index = 0; index < 10; index++)
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: index < 4 ? colors.df : colors.dl,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          _Bar(width: 200, height: 10, color: colors.well),
          const SizedBox(height: TdSize.sp12),
          _Bar(width: 150, height: 10, color: colors.well),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height, required this.color});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(TdSize.rSm),
        ),
      ),
    );
  }
}

/// The grey LAST TIME card shown while the first load runs.
class ReadyLastTimeSkeleton extends StatelessWidget {
  const ReadyLastTimeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: TdSize.sp4),
              child: Text(ReadyCopy.lastTime, style: _captionStyle(colors)),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = 0; index < 3; index++)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rTile),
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

/// The LAST TIME card when the load failed: labels with dashed empty values.
class ReadyMissingLastTime extends StatelessWidget {
  const ReadyMissingLastTime({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: TdSize.sp4),
                  child: Text(ReadyCopy.lastTime, style: _captionStyle(colors)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: TdSize.sp4),
                child: Text(ReadyCopy.notLoaded, style: _captionStyle(colors)),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 53,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (final label in ReadyCopy.missingFigures)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(
                      TdSize.sp10,
                      TdSize.sp9,
                      TdSize.sp10,
                      0,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(TdSize.rTile),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: _missingStyle(colors)),
                        const SizedBox(height: TdSize.sp6),
                        const _DashedBox(width: 44, height: 14),
                      ],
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

class _DashedBox extends StatelessWidget {
  const _DashedBox({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: TdDashed(
        color: context.td.dim,
        radius: TdSize.rXs,
        dash: 4,
        gap: 3,
      ),
    );
  }
}

/// The bottom sheet that names, saves and retries an interval plan.
class ReadySaveSheet extends StatefulWidget {
  const ReadySaveSheet({super.key, required this.controller});

  final ReadyController controller;

  @override
  State<ReadySaveSheet> createState() => _ReadySaveSheetState();
}

class _ReadySaveSheetState extends State<ReadySaveSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.controller.planName.value,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final controller = widget.controller;
    final stage = controller.saveStage.value;
    final limit =
        stage == ReadySaveStage.naming && controller.planLimitReached;
    final meters = controller.intervalRepDistanceM ?? 0;
    return Container(
      height: limit ? 265 : 268,
      padding: EdgeInsets.fromLTRB(
        TdSize.sp18,
        TdSize.sp10,
        TdSize.sp18,
        limit ? TdSize.sp16 : TdSize.sp32,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
          const SizedBox(height: TdSize.sp12),
          Text(
            ReadyCopy.saveIntervals,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsValue,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 24 / TdSize.fsValue,
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          SizedBox(
            height: 17,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                ReadyCountDots(
                  count: controller.intervalReps,
                  dotSize: 12,
                  gap: TdSize.sp4,
                  dashWidth: 8,
                ),
                Flexible(
                  child: Text(
                    ReadyCopy.planSummary(
                      controller.intervalReps,
                      meters,
                      controller.intervalRestSec,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          Container(
            height: 56,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp14,
              TdSize.sp10,
              TdSize.sp14,
              TdSize.sp9,
            ),
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rXl),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ReadyCopy.name,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: true,
                    cursorColor: colors.acx,
                    cursorWidth: 2,
                    textInputAction: TextInputAction.done,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 20 / TdSize.fsTitleSm,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: controller.setPlanName,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TdSize.sp12),
          if (limit)
            SizedBox(
              height: 30,
              child: Row(
                spacing: TdSize.sp6,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    TdIcons.circleAlert,
                    size: 14,
                    color: _alertIconColor(context),
                  ),
                  Expanded(
                    child: Text(
                      ReadyCopy.planLimit(ReadyController.planLimit),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwSemibold,
                        color: colors.acx,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (stage == ReadySaveStage.failed)
            SizedBox(
              height: 17,
              child: Row(
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.circleAlert, size: 15, color: colors.acx),
                  Expanded(
                    child: Text(
                      ReadyCopy.notSaved,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwSemibold,
                        color: colors.acx,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 17,
              child: Row(
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.bookmarkPlus, size: 15, color: colors.acx),
                  Expanded(
                    child: Text(
                      ReadyCopy.upToTenKept,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsLabel,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 17 / TdSize.fsLabel,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: TdSize.sp12),
          if (stage == ReadySaveStage.saving)
            _SavingButton(colors: colors)
          else if (stage == ReadySaveStage.failed)
            TdButton(
              label: ReadyCopy.tryAgain,
              icon: TdIcons.refreshCw,
              onPressed: controller.retrySave,
            )
          else if (limit)
            const Opacity(
              opacity: 0.5,
              child: TdButton(
                label: ReadyCopy.save,
                icon: TdIcons.check,
                onPressed: null,
              ),
            )
          else
            TdButton(
              label: ReadyCopy.save,
              icon: TdIcons.check,
              disabled: controller.planName.value.trim().isEmpty,
              onPressed: controller.savePlan,
            ),
        ],
      ),
    );
  }
}

/// The alert icon in the limit error line takes the off-day warning colour,
/// as OpenPencil draws it, while the line itself uses the on-day accent.
Color _alertIconColor(BuildContext context) {
  final mode = Theme.of(context).brightness == Brightness.dark
      ? TdMode.dark
      : TdMode.light;
  return TdColors.of(mode, TdDayState.off).acx;
}

class _SavingButton extends StatelessWidget {
  const _SavingButton({required this.colors});

  final TdColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var index = 0; index < 3; index++) ...[
            if (index > 0) const SizedBox(width: TdSize.sp4),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: index == 0 ? colors.acx : colors.df,
                shape: BoxShape.circle,
              ),
            ),
          ],
          const SizedBox(width: TdSize.sp12),
          Text(
            ReadyCopy.saving,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitleSm,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _captionStyle(TdColors colors) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwMedium,
  color: colors.mut,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

TextStyle _subStyle(TdColors colors) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwRegular,
  color: colors.mut,
  height: 14 / TdSize.fsCaption,
);

TextStyle _missingStyle(TdColors colors) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwRegular,
  color: colors.dim,
  height: 14 / TdSize.fsCaption,
);
