// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/today/controllers/today_briefs_controller.dart';
import 'package:heliolytics/modules/today/views/today_brief_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The brief cards to draw for [controller]; none when there is no brief, so
/// the page keeps no gap for one. The evening draws the week's alone.
List<Widget> todayBriefCards(
  TodayBriefsController controller, {
  VoidCallback? onOpenAsk,
  bool evening = false,
}) => [
  if (!evening)
    if (controller.morning case final text?)
      TodayBriefCard(
        caption: TodayBriefCopy.morning,
        text: text,
        onTap: onOpenAsk,
      )
    else if (controller.writingMorning)
      const TodayBriefWriting(),
  if (controller.week case final text?)
    TodayBriefCard(caption: TodayBriefCopy.week, text: text, onTap: onOpenAsk),
];

/// One brief as plain text: a link in it is never one to tap.
class TodayBriefCard extends StatelessWidget {
  const TodayBriefCard({
    super.key,
    required this.caption,
    required this.text,
    this.onTap,
  });

  final String caption;
  final String text;

  /// Opens the Ask tab; null while the app has none.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: TodayCard(
        gap: TdSize.sp6,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp10,
            runSpacing: TdSize.sp2,
            children: [
              TodayCaption(caption),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp4,
                children: [
                  Icon(TdIcons.sparkles, size: 12, color: td.mut),
                  Text(
                    TodayBriefCopy.byAi,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
                ],
              ),
            ],
          ),
          Text(
            text,
            style: todaySans(size: TdSize.fsBody, color: td.ink, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// The still card that stands in while the server writes the morning brief.
class TodayBriefWriting extends StatelessWidget {
  const TodayBriefWriting({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: TodayBriefCopy.writing,
    child: const TodayCard(
      gap: TdSize.sp8,
      children: [
        ExcludeSemantics(child: TodayCaption(TodayBriefCopy.morning)),
        TdSkeleton(height: 12),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: 0.7,
          child: TdSkeleton(height: 12),
        ),
      ],
    ),
  );
}
