// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/app/modules/stress/views/stress_copy.dart';

/// The empty day: the OpenPencil's 10 x 3 outlined dots, the day's date and a sync
/// button.
class StressNoData extends StatelessWidget {
  const StressNoData({super.key, required this.controller});

  final StressController controller;

  static const int _columns = 10;
  static const int _rows = 3;
  static const double _dot = 15;
  static const double _gap = 7;

  static final DateFormat _dayFormat = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final width = _columns * _dot + (_columns - 1) * _gap;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp22,
        vertical: TdSize.sp26,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Center(
            child: SizedBox(
              width: width,
              child: Column(
                spacing: _gap,
                children: [
                  for (var row = 0; row < _rows; row++)
                    Row(
                      spacing: _gap,
                      children: [
                        for (var column = 0; column < _columns; column++)
                          Container(
                            width: _dot,
                            height: _dot,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.dim,
                                width: TdSize.rHair,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          Column(
            spacing: TdSize.sp4,
            children: [
              Text(
                StressCopy.noStressData,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 31 / TdSize.fsHand,
                ),
              ),
              Text(
                StressCopy.nothingRecordedOn(_dateLabel(controller.dayKey)),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
          TdButton(
            label: StressCopy.syncNow,
            icon: TdIcons.refreshCw,
            onPressed: controller.syncNow,
          ),
        ],
      ),
    );
  }

  static String _dateLabel(String dayKey) {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }
}
