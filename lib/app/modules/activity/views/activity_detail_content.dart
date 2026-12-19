// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/activity_origin.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_copy.dart';
import 'package:heliolytics/app/modules/activity/views/activity_header.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';

// OpenPencil draws the missing-detail icon 19 px; no single token matches.
const double _fileIconSize = 19;

/// The no-detail state: the workout's summary rows and the missing trace.
class ActivityDetailContent extends StatelessWidget {
  const ActivityDetailContent({super.key, required this.controller});

  final ActivityController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          ActivityHeader(controller: controller),
          ActivityCard(
            padding: const EdgeInsets.all(TdSize.sp18),
            gap: TdSize.sp10,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: TdSize.sp10,
                children: [
                  Container(
                    width: TdSize.sp40,
                    height: TdSize.sp40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rLg),
                    ),
                    child: Icon(
                      TdIcons.fileX,
                      size: _fileIconSize,
                      color: colors.acx,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TdSize.sp1,
                      children: [
                        Text(
                          'No workout detail',
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsBodyLg,
                            fontWeight: TdWeight.fwBold,
                            color: colors.ink,
                            height: 19 / TdSize.fsBodyLg,
                          ),
                        ),
                        Text(
                          'Only the session summary was saved.',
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
                ],
              ),
              _SummaryRow(label: 'STARTED', value: controller.startedText),
              _SummaryRow(label: 'ENDED', value: controller.endedText),
              _SummaryRow(label: 'DURATION', value: controller.durationText),
              _SummaryRow(
                label: 'AVG HR',
                value: controller.avgHrText == null
                    ? null
                    : '${controller.avgHrText} bpm',
              ),
            ],
          ),
          ActivityEmptyBlock(
            icon: TdIcons.activity,
            title: 'Detail missing',
            body: controller.origin.noDetailBody,
          ),
          const TdHandNote(ActivityCopy.summaryOnly),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp7),
      foregroundDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.line, width: TdSize.sp1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          Expanded(
            child: Text(
              value ?? '\u2014',
              maxLines: 1,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwSemibold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
