// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/stress_zone_parts.dart';
import 'package:heliolytics/modules/stress/views/stress_copy.dart';

/// One zone split card, used for During sleep and Whole day: a title row, a
/// three-zone bar, the legend and one caption.
class StressZoneCard extends StatelessWidget {
  const StressZoneCard({
    super.key,
    required this.title,
    required this.weights,
    required this.legendValues,
    this.icon,
    this.headerValue,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.caption,
    this.emptyMessage,
  });

  final String title;

  /// Low, medium and high in that order, used for the bar's proportions.
  final List<int> weights;

  /// Low, medium and high legend values in that order.
  final List<String> legendValues;

  final IconData? icon;
  final String? headerValue;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final String? caption;

  /// When set, the card shrinks to its title row and this centred line.
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final empty = emptyMessage;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp7,
        children: [
          _Head(
            title: title,
            icon: icon,
            headerValue: headerValue,
            actionLabel: actionLabel,
            actionIcon: actionIcon,
            onAction: onAction,
          ),
          if (empty != null)
            Container(
              constraints: const BoxConstraints(minHeight: 34),
              decoration: BoxDecoration(
                border: Border.all(color: colors.df, width: 1),
                borderRadius: BorderRadius.circular(TdSize.rMd),
              ),
              child: Center(
                heightFactor: 1,
                child: Text(
                  empty,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ),
            )
          else ...[
            StressZoneBar(weights: weights, height: 10),
            _Legend(values: legendValues),
            if (caption != null)
              Text(
                caption!,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    this.icon,
    this.headerValue,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final IconData? icon;
  final String? headerValue;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final action = actionLabel;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp2,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            if (icon != null) Icon(icon, size: 15, color: colors.acx),
            Text(
              title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ],
        ),
        if (action != null)
          TdTap(
            onTap: onAction,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp2,
              children: [
                Text(
                  action,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwBold,
                    color: colors.acx,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                if (actionIcon != null)
                  Icon(actionIcon, size: 12, color: colors.acx),
              ],
            ),
          )
        else if (headerValue != null)
          Text(
            headerValue!,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.values});

  final List<String> values;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: TdSize.sp14,
      runSpacing: TdSize.sp4,
      children: [
        for (final zone in StressZone.values)
          MergeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp4,
              children: [
                StressZoneDot(zone: zone),
                Text(
                  StressCopy.zone(zone),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
                Text(
                  values[zone.index],
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
