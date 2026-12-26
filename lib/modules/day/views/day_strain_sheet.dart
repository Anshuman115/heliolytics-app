// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/day/views/day_copy.dart';

/// The strain explanation sheet: a card anchored to the bottom over the page.
class DayStrainSheet extends StatelessWidget {
  const DayStrainSheet({super.key, required this.onClose});

  final VoidCallback onClose;

  // The OpenPencil leaves a 42 px inset under the button; the value has no token.
  static const double _bottomInset = TdSize.sp40 + TdSize.sp2;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp22,
        TdSize.sp16,
        TdSize.sp22,
        TdSize.sp18,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: _bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: TdGrabHandle(),
              ),
              Row(
                children: [
                  Text(
                    'STRAIN',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.mut,
                      letterSpacing: TdSize.lsCaps,
                    ),
                  ),
                  const Spacer(),
                  Icon(TdIcons.info, size: TdSize.sp15, color: colors.mut),
                ],
              ),
              Text(
                DayCopy.strainSheetTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsH2,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  letterSpacing: -0.8,
                  height: 1.27,
                ),
              ),
              Text(
                'Strain counts heart-rate effort over time.',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 1.45,
                ),
              ),
              Text(
                'Read the zone split with the weekly pattern.',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 1.45,
                ),
              ),
              Row(
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.sparkles, size: TdSize.sp16, color: colors.acx),
                  Expanded(
                    child: Text(
                      'Zones + weekly pattern, together.',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              TdTap(
                onTap: onClose,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: TdSize.sp40 + TdSize.sp4,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rXl),
                  ),
                  child: Text(
                    'Got it',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.onac,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
