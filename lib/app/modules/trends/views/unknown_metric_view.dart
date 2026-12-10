// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

/// The Trends body shown when a link names a metric the app does not have.
class TrendsUnknownMetric extends StatelessWidget {
  const TrendsUnknownMetric({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rScreen),
            ),
            child: Text(
              '?',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsVerdict,
                fontWeight: TdWeight.fwBold,
                color: td.acx,
                height: 1,
              ),
            ),
          ),
          Text(
            'Unknown metric',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
              height: 31 / TdSize.fsHand,
            ),
          ),
          Text(
            'This link points nowhere.',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          SizedBox(
            width: 200,
            child: TdButton(
              label: 'Back to trends',
              onPressed: controller.backToTrends,
            ),
          ),
        ],
      ),
    );
  }
}
