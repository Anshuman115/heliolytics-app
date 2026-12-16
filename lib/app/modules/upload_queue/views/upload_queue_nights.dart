// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_copy.dart';

/// The card of nights behind the waiting upload.
class UploadQueueNights extends StatelessWidget {
  const UploadQueueNights({
    super.key,
    required this.rows,
    required this.inSend,
  });

  final List<UploadNightRow> rows;

  /// True while a send runs: waiting nights then say Waiting, not their kinds.
  final bool inSend;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            _NightRow(row: rows[index], divider: index > 0, inSend: inSend),
            if (rows[index].status == UploadNightStatus.sending)
              _ProgressDots(percent: rows[index].percent),
          ],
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
    final status = row.status;
    final sent = status == UploadNightStatus.sent;
    final sending = status == UploadNightStatus.sending;
    final sub = switch (status) {
      UploadNightStatus.sent => UploadQueueCopy.sentLabel,
      UploadNightStatus.sending => UploadQueueCopy.sending(row),
      UploadNightStatus.waiting when inSend => UploadQueueCopy.waitingLabel,
      UploadNightStatus.waiting => UploadQueueCopy.kinds(row.night.kinds),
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
            child: Icon(TdIcons.moon, size: 16, color: colors.acx),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  UploadQueueCopy.night(row.night.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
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
          if (sending)
            Text(
              UploadQueueCopy.percent(row.percent),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            )
          else
            Text(
              UploadQueueCopy.size(row.night.bytes),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: sent ? TdWeight.fwRegular : TdWeight.fwBold,
                color: sent ? colors.mut : colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          if (sent) Icon(TdIcons.check, size: 16, color: colors.acx),
        ],
      ),
    );
  }
}

/// Ten dots under the sending night: sent ones filled, the next one ringed.
class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.percent});

  static const int _count = 10;

  final int percent;

  @override
  Widget build(BuildContext context) {
    final filled = (percent / 10).ceil().clamp(0, _count - 1).toInt();
    return Padding(
      padding: const EdgeInsets.only(bottom: TdSize.sp10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < _count; index++)
            TdDot(
              kind: index < filled
                  ? DotKind.good
                  : (index == filled ? DotKind.pending : DotKind.empty),
            ),
        ],
      ),
    );
  }
}

/// The loading shapes OpenPencil draws in place of the nights.
class UploadQueueNightsLoading extends StatelessWidget {
  const UploadQueueNightsLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
                  _bar(colors, 150, 12, TdSize.rSm),
                  const Spacer(),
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
