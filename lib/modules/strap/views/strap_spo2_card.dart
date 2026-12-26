// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';

/// The SpO2 settings card: all-day toggle, low-alert segment and the caption
/// for what the strap reported.
class StrapSpo2Card extends StatelessWidget {
  const StrapSpo2Card({
    super.key,
    required this.controller,
    required this.locked,
    required this.lowAlertChoices,
  });

  final List<int> lowAlertChoices;

  final StrapController controller;

  /// True while a change would be dropped: see
  /// [StrapController.settingsLocked].
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final loading = state == StrapPageState.spo2Loading;
    final applying = state == StrapPageState.applying;
    final captionKind = controller.healthCaption;
    final caption = StrapCopy.healthCaption(
      state,
      captionKind,
      controller.lowAlertChoice,
      controller.lowAlertReported,
      controller.healthState.error,
    );
    final icon = _captionIcon(state, captionKind);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp11,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 26),
            child: Row(
              children: [
                Icon(TdIcons.droplet, size: TdSize.sp16, color: colors.acx),
                const SizedBox(width: TdSize.sp6),
                Expanded(
                  child: Text(
                    StrapCopy.allDaySpo2,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                ),
                const SizedBox(width: TdSize.sp8),
                if (loading)
                  const TdSkeleton(
                    width: 42,
                    height: 26,
                    radius: TdSize.rToggle,
                  )
                else if (controller.allDayUnread)
                  // Nothing was read from the strap yet, so the switch has no
                  // honest value: the state word stands in for it.
                  Text(
                    StrapCopy.notReadYet,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                    ),
                  )
                else
                  TdToggle(
                    label: StrapCopy.allDaySpo2,
                    value: controller.allDayChoice,
                    onChanged: locked ? null : controller.setAllDay,
                  ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 14),
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: Text(
                    StrapCopy.lowSpo2Alert,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ),
                Text(
                  StrapCopy.threshold(
                    controller.thresholdValue,
                    controller.lowAlertChoice,
                  ),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
              ],
            ),
          ),
          if (loading)
            const TdSkeleton(height: 36, radius: TdSize.rTile)
          else if (lowAlertChoices.isNotEmpty)
            // The write in flight fades its own value; any other lock dims the
            // choices as it dims the switch.
            Opacity(
              opacity: locked && !applying ? 0.4 : 1,
              child: _Segment(
                controller: controller,
                choices: lowAlertChoices,
                dimmed: applying,
                locked: locked,
              ),
            ),
          // A save that failed is said in every state of the page.
          if (!controller.kindsHero ||
              captionKind == StrapHealthCaption.failed) ...[
            if (loading)
              const SizedBox(
                height: 9,
                child: TdSkeleton(height: 9, radius: TdSize.rPill),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 14),
                child: caption == null
                    ? const SizedBox.shrink()
                    : Row(
                        spacing: TdSize.sp6,
                        children: [
                          if (icon != null)
                            Icon(icon, size: 13, color: colors.acx),
                          Expanded(
                            child: Text(
                              caption,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsCaption,
                                fontWeight: TdWeight.fwRegular,
                                color: colors.mut,
                                height: 14 / TdSize.fsCaption,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ],
      ),
    );
  }

  /// The glyph OpenPencil puts before the caption, when the caption needs one.
  static IconData? _captionIcon(
    StrapPageState state,
    StrapHealthCaption caption,
  ) {
    if (state == StrapPageState.statusUnavailable) {
      return TdIcons.info;
    }
    return switch (caption) {
      StrapHealthCaption.neverRead ||
      StrapHealthCaption.strapUnknown => TdIcons.info,
      StrapHealthCaption.mismatch ||
      StrapHealthCaption.failed => TdIcons.triangleAlert,
      StrapHealthCaption.applying => TdIcons.loader,
      StrapHealthCaption.agrees || StrapHealthCaption.reading => null,
    };
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.controller,
    required this.choices,
    required this.dimmed,
    required this.locked,
  });

  final List<int> choices;

  final StrapController controller;
  final bool locked;

  /// True while a write is in flight, when OpenPencil fades the chosen value.
  final bool dimmed;

  /// The narrowest a choice gets before the segment wraps.
  static const double _minChoiceWidth = 28;

  /// Page, card and segment padding on both sides.
  static const double _sideInsets =
      2 * (TdSize.sp16 + TdSize.sp18 + TdSize.sp4);

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final scaler = MediaQuery.textScalerOf(context);
    // Counted from the screen: the page measures intrinsic heights, which a
    // LayoutBuilder cannot answer.
    final width = MediaQuery.sizeOf(context).width - _sideInsets;
    final perRow = math.max(
      1,
      (width + TdSize.sp4) ~/ (scaler.scale(_minChoiceWidth) + TdSize.sp4),
    );
    final columns = math.min(perRow, choices.length);
    return Container(
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Column(
        spacing: TdSize.sp4,
        children: [
          for (var from = 0; from < choices.length; from += columns)
            SizedBox(
              height: math.max(28, scaler.scale(17)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp4,
                children: [
                  for (var i = from; i < from + columns; i++)
                    Expanded(
                      child: i < choices.length
                          ? _choice(choices[i])
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _choice(int value) => _SegmentChoice(
    label: StrapCopy.thresholdChoice(value),
    selected: value == controller.lowAlertSelected,
    dimmed: dimmed,
    locked: locked,
    onTap: locked || value == controller.lowAlertSelected
        ? null
        : () => controller.setLowAlert(value),
  );
}

class _SegmentChoice extends StatelessWidget {
  const _SegmentChoice({
    required this.label,
    required this.selected,
    required this.dimmed,
    required this.locked,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool dimmed;
  final bool locked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      selected: selected,
      control: locked,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? (dimmed ? colors.card : colors.ink) : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            color: selected ? (dimmed ? colors.dim : colors.bg) : colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    );
  }
}
