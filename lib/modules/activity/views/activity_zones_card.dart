// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/modules/activity/views/activity_parts.dart';

/// The zone split: the caption with its Edit entry, then two rows of three
/// tiles, each tile the zone's share, its bpm range and its minutes.
class ActivityZonesCard extends StatelessWidget {
  const ActivityZonesCard({
    super.key,
    required this.tiles,
    required this.onEdit,
    this.empty,
  });

  /// Opens the heart-rate zones.
  final VoidCallback onEdit;

  final List<ActivityZoneTile> tiles;

  /// Replaces the tiles when the strap recorded no zone dwell.
  final Widget? empty;

  static const int _perRow = 3;

  @override
  Widget build(BuildContext context) {
    return ActivityCard(
      gap: TdSize.sp6,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            const Expanded(child: ActivityCaption('ZONES')),
            Text(
              'BPM',
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: context.td.mut,
                letterSpacing: 1,
              ),
            ),
            TdPill(label: 'Edit', tone: PillTone.well, onTap: onEdit),
          ],
        ),
        if (empty != null)
          empty!
        else
          for (var start = 0; start < tiles.length; start += _perRow)
            Row(
              spacing: TdSize.sp6,
              children: [
                for (var i = start; i < start + _perRow; i++)
                  Expanded(
                    child: i < tiles.length
                        ? _ZoneTile(tile: tiles[i])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
      ],
    );
  }
}

class _ZoneTile extends StatelessWidget {
  const _ZoneTile({required this.tile});

  final ActivityZoneTile tile;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp9,
        TdSize.sp7,
        TdSize.sp9,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          Row(
            children: [
              Text(
                'Z${tile.index}',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Text(
                tile.percentText,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  color: tile.isEmpty ? colors.dim : colors.ink,
                ),
              ),
            ],
          ),
          Text(
            tile.rangeText,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
            ),
          ),
          Text(
            tile.timeText,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}
