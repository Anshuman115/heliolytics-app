// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/modules/route_map/controllers/route_map_controller.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';

TextStyle _text(double size, Color color, [FontWeight? weight]) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight ?? TdWeight.fwRegular,
  color: color,
);

/// The zone legend when the route has zones, the kilometre chips and the line about the chosen one.
class RouteMapSplits extends StatelessWidget {
  const RouteMapSplits({super.key, required this.controller});

  final RouteMapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final splits = controller.route.value?.splits ?? const [];
    final selected = controller.selectedSplit;
    final hasZones =
        controller.route.value?.points.any((point) => point.zone != null) ??
        false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Wrap(
          spacing: TdSize.sp10,
          runSpacing: TdSize.sp4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var zone = 1; hasZones && zone <= 5; zone++)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp4,
                children: [
                  Container(
                    width: TdSize.sp10,
                    height: TdSize.sp10,
                    decoration: BoxDecoration(
                      color: zoneColor(colors, zone),
                      shape: BoxShape.circle,
                      border: zone == 5 ? Border.all(color: colors.ink) : null,
                    ),
                  ),
                  Text('Z$zone', style: _text(TdSize.fsCaption, colors.mut)),
                ],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp4,
              children: [
                Icon(TdIcons.smartphone, size: 14, color: colors.mut),
                Text(
                  RouteMapCopy.phoneOnly,
                  style: _text(TdSize.fsCaption, colors.mut),
                ),
              ],
            ),
          ],
        ),
        if (splits.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                for (final split in splits)
                  TdTap(
                    selected: controller.selectedKm.value == split.km,
                    onTap: () => controller.toggleKm(split.km),
                    child: _Chip(
                      km: split.km,
                      sec: split.sec,
                      selected: controller.selectedKm.value == split.km,
                    ),
                  ),
              ],
            ),
          ),
          if (selected != null) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: TdSize.sp10,
              children: [
                Text(
                  RouteMapCopy.kmTime(selected.km, selected.sec),
                  style: _text(TdSize.fsH3, colors.ink, TdWeight.fwBold),
                ),
                Text(
                  RouteMapCopy.kmStats(selected.hr, controller.selectedZone),
                  style: _text(TdSize.fsLabel, colors.acx, TdWeight.fwBold),
                ),
              ],
            ),
            Text(
              RouteMapCopy.tapAgain,
              style: _text(TdSize.fsSm, colors.mut),
            ),
          ] else
            Text(RouteMapCopy.tapKm, style: _text(TdSize.fsSm, colors.mut)),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.km, required this.sec, required this.selected});

  final int km;
  final int sec;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: selected ? colors.ink : colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        children: [
          Text(
            RouteMapCopy.km(km),
            style: _text(TdSize.fsXs, selected ? colors.bg : colors.mut),
          ),
          Text(
            RouteMapCopy.clock(sec),
            style: _text(
              TdSize.fsBody,
              selected ? colors.bg : colors.ink,
              TdWeight.fwBold,
            ),
          ),
        ],
      ),
    );
  }
}
