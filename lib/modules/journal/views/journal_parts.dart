// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';

TextStyle journalSans({
  required double size,
  required Color color,
  FontWeight weight = TdWeight.fwRegular,
  double? height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// The small tracked caption over a part of the page.
class JournalCaption extends StatelessWidget {
  const JournalCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: journalSans(
      size: TdSize.fsXs,
      weight: TdWeight.fwMedium,
      color: context.td.mut,
    ).copyWith(letterSpacing: TdSize.lsCaps),
  );
}

/// The mark on a note the server does not have.
class JournalNotSaved extends StatelessWidget {
  const JournalNotSaved({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp4,
      children: [
        Icon(TdIcons.circleAlert, size: 13, color: td.acx),
        Text(
          JournalCopy.notSaved,
          style: journalSans(
            size: TdSize.fsCaption,
            weight: TdWeight.fwMedium,
            color: td.acx,
          ),
        ),
      ],
    );
  }
}

/// A tag the owner can choose. A long own tag is cut instead of leaving the
/// sheet.
class JournalTagChip extends StatelessWidget {
  const JournalTagChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// Null while the day has no room for another tag.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final color = selected ? td.onac : (onTap == null ? td.dim : td.ink);
    final large = tdLargeText(context);
    return TdTap(
      selected: selected,
      control: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: selected ? td.ac : td.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            if (selected) Icon(TdIcons.check, size: 14, color: color),
            Flexible(
              child: Text(
                label,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: journalSans(
                  size: TdSize.fsLabel,
                  weight: TdWeight.fwBold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
