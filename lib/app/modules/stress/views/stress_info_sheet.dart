// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/stress/views/stress_copy.dart';

/// The Stress scale sheet, drawn over the page with a scrim.
class StressInfoSheet extends StatelessWidget {
  const StressInfoSheet({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 282,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp12,
              TdSize.sp20,
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                SizedBox(
                  height: 30,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        StressCopy.infoTitle,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          letterSpacing: -0.3,
                          height: 24 / TdSize.fsValue,
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onClose,
                        child: Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.well,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(TdIcons.x, size: 15, color: colors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  StressCopy.infoNote,
                  style: TextStyle(
                    fontFamily: TdFont.fontHand,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.acx,
                    height: 33 / TdSize.fsH2,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 288,
                    height: 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: stressMediumMin.round(),
                            child: ColoredBox(color: colors.dl),
                          ),
                          Expanded(
                            flex: (stressHighMin - stressMediumMin).round(),
                            child: ColoredBox(color: colors.df),
                          ),
                          Expanded(
                            flex: (100 - stressHighMin).round(),
                            child: ColoredBox(color: colors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (
                  var index = 0;
                  index < StressCopy.infoRanges.length;
                  index++
                )
                  _ScaleRow(
                    range: StressCopy.infoRanges[index],
                    zone: StressCopy.zone(StressZone.values[index]),
                  ),
                TdButton(label: StressCopy.gotIt, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScaleRow extends StatelessWidget {
  const _ScaleRow({required this.range, required this.zone});

  final String range;
  final String zone;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsSm,
      fontWeight: TdWeight.fwRegular,
      color: colors.mut,
      height: 15 / TdSize.fsSm,
    );
    return SizedBox(
      height: 19,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              range,
              style: style.copyWith(
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
              ),
            ),
            Text(zone, style: style),
          ],
        ),
      ),
    );
  }
}
