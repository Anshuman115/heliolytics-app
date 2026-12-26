// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_copy.dart';

/// The card of parts that wait on the phone.
class UploadQueueNights extends StatelessWidget {
  const UploadQueueNights({
    super.key,
    required this.rows,
    required this.inSend,
  });

  final List<UploadNightRow> rows;

  /// True while a send runs: its rows say Sending and Waiting.
  final bool inSend;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++)
            _NightRow(row: rows[index], divider: index > 0, inSend: inSend),
        ],
      ),
    );
  }
}

class _NightRow extends StatelessWidget {
  const _NightRow({
    required this.row,
    required this.divider,
    required this.inSend,
  });

  final UploadNightRow row;
  final bool divider;
  final bool inSend;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dayKey = row.dayKey;
    final sub = switch (row.status) {
      UploadNightStatus.sending => UploadQueueCopy.sendingLabel,
      UploadNightStatus.waiting when inSend => UploadQueueCopy.waitingLabel,
      UploadNightStatus.waiting => null,
    };
    return Container(
      padding: EdgeInsets.only(
        top: divider ? TdSize.sp11 : TdSize.sp12,
        bottom: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        border: divider
            ? Border(top: BorderSide(color: colors.line, width: 1))
            : null,
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(TdIcons.upload, size: 16, color: colors.acx),
          ),
          // The size moves under the date when both do not fit.
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: TdSize.sp12,
              runSpacing: TdSize.sp1,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp1,
                  children: [
                    Text(
                      dayKey == null
                          ? UploadQueueCopy.savedUpload
                          : UploadQueueCopy.savedOn(dayKey),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBody,
                        fontWeight: TdWeight.fwBold,
                        color: colors.ink,
                        height: 18 / TdSize.fsBody,
                      ),
                    ),
                    if (sub != null)
                      Text(
                        sub,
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
                Text(
                  UploadQueueCopy.size(row.bytes),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The loading shapes OpenPencil draws in place of the uploads.
class UploadQueueNightsLoading extends StatelessWidget {
  const UploadQueueNightsLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        children: [
          for (var index = 0; index < 3; index++)
            Container(
              padding: EdgeInsets.only(
                top: index > 0 ? TdSize.sp11 : TdSize.sp12,
                bottom: TdSize.sp12,
              ),
              decoration: BoxDecoration(
                border: index > 0
                    ? Border(top: BorderSide(color: colors.line, width: 1))
                    : null,
              ),
              child: Row(
                spacing: TdSize.sp12,
                children: [
                  _bar(colors, 36, 36, TdSize.rLg),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _bar(colors, 150, 12, TdSize.rSm),
                    ),
                  ),
                  _bar(colors, 40, 12, TdSize.rSm),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(TdColors colors, double width, double height, double radius) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
