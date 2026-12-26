// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/modules/setup/views/setup_wizard_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Welcome: the 30-night baseline promise before any setup work.
class WelcomeView extends GetView<SetupController> {
  const WelcomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return SetupWizardLayout(
      stepLabel: 'SETUP',
      activeSegment: 0,
      titleLines: const ['Your baseline', 'starts here'],
      body: const _WelcomeBody(),
      action: SetupCta(
        action: TdButton.setup(
          label: 'Get started',
          icon: TdIcons.arrowRight,
          onPressed: () => Get.toNamed(SetupWizard.start),
        ),
      ),
    );
  }
}

class _WelcomeBody extends StatelessWidget {
  const _WelcomeBody();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp12,
      children: [
        const _Baseline(),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(top: TdSize.sp8),
          child: Text(
            'A GOOD DAY',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
        ),
        const Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(child: TdSignal(label: 'Sleep', value: '86')),
            Expanded(child: TdSignal(label: 'Recovery', value: '78')),
            Expanded(child: TdSignal(label: 'Load', value: '12.4')),
          ],
        ),
      ],
    );
  }
}

class _Baseline extends StatelessWidget {
  const _Baseline();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: TdSize.sp12,
            runSpacing: TdSize.sp8,
            children: [
              Text(
                '30',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsHero,
                  fontWeight: TdWeight.fwBold,
                  letterSpacing: -5,
                  height: 0.82,
                  color: colors.ink,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: TdSize.sp12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp1,
                  children: [
                    Text(
                      'nights',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValueLg,
                        fontWeight: TdWeight.fwBold,
                        height: 27 / TdSize.fsValueLg,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      'to your baseline',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        height: 15 / TdSize.fsSm,
                        color: colors.mut,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp8,
            children: [
              for (var row = 0; row < 3; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp8,
                  children: [
                    for (var dot = 0; dot < 10; dot++)
                      const TdDot(kind: DotKind.empty),
                  ],
                ),
            ],
          ),
          Text(
            'one sync a day',
            style: TextStyle(
              fontFamily: TdFont.fontHand,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwSemibold,
              height: 28 / TdSize.fsH3,
              color: colors.acx,
            ),
          ),
        ],
      ),
    );
  }
}
