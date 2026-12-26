// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/journal/controllers/journal_day_controller.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_parts.dart';
import 'package:heliolytics/modules/journal/views/journal_sheet.dart';

/// The one row the journal has on Today: the selected day's tags, or the way
/// to add a note. It opens the sheet for that day.
class JournalTodayRow extends StatelessWidget {
  const JournalTodayRow({super.key, required this.controller});

  final JournalDayController controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    final td = context.td;
    final note = controller.note;
    final written = note != null && !note.isEmpty;
    return TdTap(
      onTap: () => openJournalSheet(
        context,
        dayKey: controller.day.value,
        known: controller.stored.value,
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 53),
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp14,
          vertical: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Icon(
              written ? TdIcons.tag : TdIcons.pencil,
              size: 17,
              color: td.acx,
            ),
            Expanded(
              child: Text(
                written
                    ? JournalCopy.line(note)
                    // A day that was not read may have a note already.
                    : note == null
                    ? JournalCopy.title
                    : JournalCopy.addNote,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: journalSans(
                  size: TdSize.fsBody,
                  weight: TdWeight.fwMedium,
                  color: td.ink,
                ),
              ),
            ),
            if (controller.unsaved) const JournalNotSaved(),
            Icon(TdIcons.chevronRight, size: 14, color: td.dim),
          ],
        ),
      ),
    );
  });
}
