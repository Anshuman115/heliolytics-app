// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_copy.dart';

/// The card of the last seven nights, today last.
class UploadQueueWeek extends StatelessWidget {
  const UploadQueueWeek({super.key, required this.days, required this.allSent});

  final List<UploadQueueDay> days;
  final bool allSent;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                UploadQueueCopy.lastSevenNights,
                style: _caption(colors, TdWeight.fwMedium),
              ),
              if (allSent)
                Text(
                  UploadQueueCopy.allSent,
                  style: _caption(colors, TdWeight.fwRegular),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < days.length; index++)
                SizedBox(
                  width: 36,
                  child: Column(
                    spacing: TdSize.sp6,
                    children: [
                      SizedBox(
                        height: 20,
                        child: TdDot(
                          kind: index == days.length - 1
                              ? DotKind.today
                              : (days[index].sent
                                    ? DotKind.good
                                    : DotKind.empty),
                        ),
                      ),
                      Text(
                        UploadQueueCopy.initial(days[index].date),
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsXs,
                          fontWeight: TdWeight.fwMedium,
                          color: colors.dim,
                          height: 13 / TdSize.fsXs,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  TextStyle _caption(TdColors colors, FontWeight weight) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: weight,
    letterSpacing: weight == TdWeight.fwMedium ? 1.4 : null,
    color: colors.mut,
    height: 14 / TdSize.fsCaption,
  );
}

/// One switch row in its own card.
class UploadQueueSetting extends StatelessWidget {
  const UploadQueueSetting({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(icon, size: 18, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          TdToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
