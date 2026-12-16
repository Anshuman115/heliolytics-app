// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';

/// The empty day: the OpenPencil's 10 x 3 outlined dots, the day's title and a sync
/// button.
class BodyEmptyDay extends StatelessWidget {
  const BodyEmptyDay({super.key, required this.controller});

  final BodyController controller;

  static const int _columns = 10;
  static const int _rows = 3;
  static const double _dot = 15;
  static const double _gap = 7;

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
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          SizedBox(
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
                              strokeAlign: BorderSide.strokeAlignInside,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Column(
            spacing: TdSize.sp4,
            children: [
              Text(
                BodyCopy.noBodyData,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 31 / TdSize.fsHand,
                ),
              ),
              Text(
                '${controller.title}${BodyCopy.hasNoReadings}',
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
          SizedBox(
            width: width,
            child: TdButton(
              label: BodyCopy.syncNow,
              icon: TdIcons.refreshCw,
              onPressed: controller.syncNow,
            ),
          ),
        ],
      ),
    );
  }
}
