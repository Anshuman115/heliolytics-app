// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';

// OpenPencil sizes the skeleton bars by hand; the numbers are the export values.
const double _tile = 46;
const double _nameBar = 150;
const double _handleBar = 110;
const double _heroCaption = 64;
const double _heroBarWidth = 140;
const double _heroBarHeight = 52;
const double _chartCaption = 90;
const double _chartBarWidth = 288;
const double _chartBarHeight = 92;
const double _zonesCaption = 70;
const double _zoneBarWidth = 86;
const double _zoneBarHeight = 58;

/// The loading state: the header, hero, chart and zones skeletons.
class ActivityLoadingContent extends StatelessWidget {
  const ActivityLoadingContent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp12,
          children: [
            ActivitySkeletonBar(width: _tile, height: _tile),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp6,
              children: [
                ActivitySkeletonBar(width: _nameBar, height: TdSize.sp14),
                ActivitySkeletonBar(width: _handleBar, height: TdSize.sp10),
              ],
            ),
          ],
        ),
        _SkeletonCard(
          gap: TdSize.sp8,
          bars: [
            (width: _heroCaption, height: TdSize.sp10),
            (width: _heroBarWidth, height: _heroBarHeight),
          ],
        ),
        _SkeletonCard(
          gap: TdSize.sp10,
          bars: [
            (width: _chartCaption, height: TdSize.sp10),
            (width: _chartBarWidth, height: _chartBarHeight),
          ],
        ),
        _SkeletonCard(
          gap: TdSize.sp8,
          bars: [(width: _zonesCaption, height: TdSize.sp10)],
          zoneRows: true,
        ),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({
    required this.gap,
    required this.bars,
    this.zoneRows = false,
  });

  final double gap;
  final List<({double width, double height})> bars;

  /// Draws the two rows of three zone bars under the caption bar.
  final bool zoneRows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          for (final bar in bars)
            Align(
              alignment: Alignment.centerLeft,
              child: ActivitySkeletonBar(width: bar.width, height: bar.height),
            ),
          if (zoneRows)
            for (var row = 0; row < 2; row++)
              Row(
                spacing: TdSize.sp6,
                children: [
                  for (var i = 0; i < 3; i++)
                    const Expanded(
                      child: ActivitySkeletonBar(
                        width: _zoneBarWidth,
                        height: _zoneBarHeight,
                      ),
                    ),
                ],
              ),
        ],
      ),
    );
  }
}
