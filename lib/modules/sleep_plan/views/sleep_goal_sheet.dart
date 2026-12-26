// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_goal_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_goal_copy.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_copy.dart';

/// The Sleep goal bottom sheet: the goal wheels, the need-from-age view, the
/// save failure, the saved copy and the failed read, drawn over the page the
/// route was opened from.
class SleepGoalSheet extends StatelessWidget {
  const SleepGoalSheet({
    super.key,
    required this.controller,
    required this.state,
    required this.onCancel,
    required this.onSaved,
  });

  final SleepGoalController controller;
  final SleepGoalState state;
  final VoidCallback onCancel;
  final ValueChanged<int> onSaved;

  /// The sheet heights OpenPencil draws. Its content is shorter than the sheet, so
  /// the slack sits below the buttons, above the page's bottom edge.
  double get _height => switch (state) {
    SleepGoalState.loadFailed => 189,
    SleepGoalState.needFromAge => 440,
    SleepGoalState.saveFailed => 546,
    SleepGoalState.offline => 558,
    SleepGoalState.wheels ||
    SleepGoalState.saving ||
    SleepGoalState.saved => 480,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: _height),
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp8,
        TdSize.sp20,
        TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const SizedBox(
              height: TdSize.sp8,
              child: Center(child: TdGrabHandle()),
            ),
            if (state == SleepGoalState.loadFailed)
              TdLoadFailed(
                caption: SleepGoalCopy.goalTitle,
                title: SleepGoalCopy.notLoaded,
                message: SleepGoalCopy.loadFailed,
                tryAgainLabel: SleepGoalCopy.tryAgain,
                onTryAgain: controller.load,
              )
            else if (state == SleepGoalState.needFromAge)
              _NeedView(controller: controller)
            else
              _WheelsView(
                controller: controller,
                failed: state == SleepGoalState.saveFailed,
                offline: state == SleepGoalState.offline,
                onCancel: onCancel,
                onSaved: onSaved,
              ),
          ],
        ),
      ),
    );
  }
}

/// The wheels state, with the save failure banner when saving failed.
class _WheelsView extends StatelessWidget {
  const _WheelsView({
    required this.controller,
    required this.failed,
    required this.offline,
    required this.onCancel,
    required this.onSaved,
  });

  final SleepGoalController controller;
  final bool failed;
  final bool offline;
  final VoidCallback onCancel;
  final ValueChanged<int> onSaved;

  @override
  Widget build(BuildContext context) => TdSheetContent(
    // A landed save closes the route: what it last drew leaves with it.
    open: () => controller.saving.value || !controller.saved.value,
    builder: _content,
  );

  Widget _content(BuildContext context) {
    final td = context.td;
    final value = controller.wheelMin;
    final over = controller.overNeedMin;
    final need = controller.needMin;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (offline)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: SleepGoalCopy.offlineTitle,
            subtitle: SleepGoalCopy.offlineSub,
            actionLabel: SleepGoalCopy.retry,
            onAction: controller.load,
            size: TdBannerSize.offline,
          ),
        Text(SleepGoalCopy.goalTitle, style: _caption(td)),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  value == null
                      ? SleepGoalCopy.missing
                      : SleepPlanCopy.hoursMinutes(value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    size: TdSize.fsNum28,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    height: 1,
                  ),
                ),
              ),
              if (over != null && over > 0)
                TdPill(
                  label: SleepGoalCopy.overNeed(over),
                  icon: TdIcons.trendingUp,
                  tone: PillTone.well,
                  labelColor: td.mut,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: TdSize.sp2),
          child: _Wheels(controller: controller),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 27),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.moonStar, size: TdSize.sp16, color: td.acx),
              Flexible(
                child: Text(
                  need == null
                      ? SleepGoalCopy.missing
                      : SleepGoalCopy.need(SleepPlanCopy.hoursMinutes(need)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    size: TdSize.fsBody,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
              ),
              TdPill(
                label: SleepGoalCopy.fromYourAge,
                tone: PillTone.well,
                labelColor: td.mut,
                onTap: controller.openNeedFromAge,
              ),
            ],
          ),
        ),
        if (!failed)
          Text(
            SleepGoalCopy.goalRing,
            style: _sans(
              size: TdSize.fsLabel,
              color: td.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        if (failed) _Banner(),
        Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: TdButton(
                label: SleepGoalCopy.cancel,
                kind: ButtonKind.secondary,
                disabled: controller.saving.value,
                onPressed: controller.saving.value ? null : onCancel,
              ),
            ),
            Expanded(
              child: failed
                  ? TdButton(
                      label: SleepGoalCopy.retry,
                      icon: TdIcons.refreshCw,
                      onPressed: () => _retry(),
                    )
                  : TdButton(
                      label: SleepGoalCopy.save,
                      icon: TdIcons.check,
                      disabled: !controller.canSave && !offline,
                      dimmed: offline,
                      onPressed: controller.canSave ? () => _save() : null,
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _save() async {
    final minutes = await controller.save();
    if (minutes != null) onSaved(minutes);
  }

  Future<void> _retry() async {
    final minutes = await controller.retry();
    if (minutes != null) onSaved(minutes);
  }
}

/// The minute wheel moves in fives, the hour wheel in whole hours, as OpenPencil
/// draws them: 50 55 00 05 10 beside 6 7 8 9 10.
const int _minuteStop = 5;

/// Moves the wheels to a stop, held inside the range.
void _pick(SleepGoalController controller, int delta) {
  final base = controller.wheelMin;
  if (base == null) return;
  final range = controller.limit;
  final next = base + delta;
  controller.setDraft(range == null ? next : next.clamp(range.min, range.max));
}

/// The two five-stop wheels: hours beside minutes.
class _Wheels extends StatelessWidget {
  const _Wheels({required this.controller});

  final SleepGoalController controller;

  @override
  Widget build(BuildContext context) {
    final value = controller.wheelMin;
    final hour = value == null ? null : value ~/ 60;
    final minute = value == null ? null : value % 60;
    return SizedBox(
      height: 200,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          _Wheel(
            stops: [
              for (var index = 0; index < 5; index++)
                hour == null ? '' : (hour + index - 2).toString(),
            ],
            unit: 'h',
            onStop: (index) => _pick(controller, (index - 2) * 60),
          ),
          _Wheel(
            stops: [
              for (var index = 0; index < 5; index++)
                minute == null
                    ? ''
                    : ((minute + (index - 2) * _minuteStop) % 60)
                          .toString()
                          .padLeft(2, '0'),
            ],
            unit: 'm',
            onStop: (index) => _pick(controller, (index - 2) * _minuteStop),
          ),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.stops, required this.unit, required this.onStop});

  final List<String> stops;
  final String unit;
  final ValueChanged<int> onStop;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      width: 110,
      child: Column(
        children: [
          for (var index = 0; index < stops.length; index++)
            TdTap(
              onTap: () => onStop(index),
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: index == 2
                    ? BoxDecoration(
                        color: td.well,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      )
                    : null,
                child: index == 2
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: TdSize.sp4,
                        children: [
                          Text(
                            stops[index],
                            style: _sans(
                              size: TdSize.fsNum28,
                              weight: TdWeight.fwBold,
                              color: td.ink,
                              height: 1,
                            ),
                          ),
                          Text(
                            unit,
                            style: _sans(
                              size: TdSize.fsLabel,
                              color: td.mut,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        stops[index],
                        style: _sans(
                          size: index == 1 || index == 3
                              ? TdSize.fsValueLg
                              : TdSize.fsTitle,
                          weight: TdWeight.fwMedium,
                          color: index == 1 || index == 3 ? td.mut : td.dim,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: td.onac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(TdIcons.cloudOff, size: 22, color: td.ac),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  SleepGoalCopy.couldNotSave,
                  style: _sans(
                    size: TdSize.fsTitleSm,
                    weight: TdWeight.fwBold,
                    color: td.onac,
                    height: 20 / TdSize.fsTitleSm,
                  ),
                ),
                Text(
                  SleepGoalCopy.noCloud,
                  style: _sans(
                    size: TdSize.fsSm,
                    color: td.onac,
                    height: 15 / TdSize.fsSm,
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

/// The need-from-age view: the need, its source ladder and the two choices.
class _NeedView extends StatelessWidget {
  const _NeedView({required this.controller});

  final SleepGoalController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final td = context.td;
    final need = controller.needMin;
    final value = need == null
        ? SleepGoalCopy.missing
        : SleepPlanCopy.hoursMinutes(need);
    final source = controller.needSource;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Text(SleepGoalCopy.needTitle, style: _caption(td)),
        SizedBox(
          height: 56,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    size: TdSize.fsNum52,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    height: 1,
                  ),
                ),
              ),
              const TdPill(
                label: SleepGoalCopy.fromYourAge,
                icon: TdIcons.cake,
                tone: PillTone.accent,
              ),
            ],
          ),
        ),
        Column(
          spacing: TdSize.sp6,
          children: [
            _SourceRow(
              label: SleepGoalCopy.profile,
              detail: source == 'profile' && need != null
                  ? SleepPlanCopy.hoursMinutes(need)
                  : SleepGoalCopy.notSet,
              active: source == 'profile',
              muted: true,
            ),
            _SourceRow(
              label: SleepGoalCopy.age,
              detail: _ageDetail(controller),
              active: source == 'age',
            ),
            _SourceRow(
              label: SleepGoalCopy.defaultSource,
              detail: SleepGoalCopy.untilYouAddAge,
              active: source == null || source == 'default',
              muted: true,
            ),
          ],
        ),
        Text(
          SleepGoalCopy.setNeedInProfile,
          style: _sans(
            size: TdSize.fsLabel,
            color: td.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
        TdButton(
          label: SleepGoalCopy.useAsGoal(value),
          icon: TdIcons.check,
          disabled: need == null,
          onPressed: need == null
              ? null
              : () {
                  controller.setDraft(need);
                  controller.closeNeedFromAge();
                },
        ),
        TdButton(
          label: SleepGoalCopy.pickMyOwn,
          kind: ButtonKind.secondary,
          onPressed: controller.closeNeedFromAge,
        ),
      ],
    );
  }

  String _ageDetail(SleepGoalController controller) {
    final years = controller.ageYears;
    if (years == null) return SleepGoalCopy.missing;
    return SleepGoalCopy.ageLine(
      years,
      controller.ageRangeMin,
      controller.ageRangeMax,
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.label,
    required this.detail,
    required this.active,
    this.muted = false,
  });

  final String label;
  final String detail;
  final bool active;

  /// The inactive rows OpenPencil dims: their label and detail stay dim even when
  /// they are not the active source.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final colour = active ? td.ink : td.dim;
    return MergeSemantics(
      child: Container(
        height: 39,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp10,
          horizontal: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: active ? td.well : null,
          border: active ? null : Border.all(color: td.line),
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp10,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: TdSize.sp12,
              height: TdSize.sp12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? td.dg : null,
                border: active ? null : Border.all(color: td.line),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              style: _sans(
                size: TdSize.fsBodyLg,
                weight: active ? TdWeight.fwBold : TdWeight.fwMedium,
                color: colour,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            Flexible(
              child: Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: _sans(
                  size: TdSize.fsSm,
                  color: muted && !active ? td.dim : td.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _caption(TdColors td) => _sans(
  size: TdSize.fsCaption,
  weight: TdWeight.fwMedium,
  color: td.mut,
  letterSpacing: 1.3,
  height: 14 / TdSize.fsCaption,
);

TextStyle _sans({
  required double size,
  FontWeight weight = TdWeight.fwRegular,
  Color? color,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);
