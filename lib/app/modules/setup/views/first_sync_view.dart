// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/app/modules/setup/views/setup_parts.dart';
import 'package:heliolytics/app/modules/setup/views/setup_wizard_layout.dart';

/// Setup step 5: the first sync, which fetches everything the strap holds.
class FirstSyncView extends GetView<FirstSyncController> {
  const FirstSyncView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final starting = controller.starting.value;
      return SetupWizardLayout(
        stepLabel: 'STEP 5 OF 5',
        activeSegment: 5,
        titleLines: const ['First sync', 'takes a while'],
        body: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp12,
          children: [
            _Line('Everything the strap holds comes over.'),
            _Tiles(),
            _Line('Keep the strap close and the app open.'),
            _ComesOverCard(),
            Spacer(),
            SetupNote('worth the wait'),
          ],
        ),
        action: SetupCta(
          action: starting
              ? const TdButton.setup(
                  label: 'Starting sync…',
                  icon: TdIcons.loader,
                  disabled: true,
                )
              : TdButton.setup(
                  label: 'Start syncing',
                  icon: TdIcons.download,
                  onPressed: () => unawaited(controller.start()),
                ),
          footer: starting
              ? const TdPill(label: 'Sync details', tone: PillTone.well)
              : null,
        ),
      );
    });
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context) {
    return const Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(child: _Tile('30', 'min at most')),
        Expanded(child: _Tile('All', 'history')),
        Expanded(child: _Tile('Once', 'then only new')),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 62,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp1,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsH3,
              fontWeight: TdWeight.fwBold,
              letterSpacing: -0.6,
              height: 28 / TdSize.fsH3,
              color: colors.ink,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              height: 13 / TdSize.fsXs,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComesOverCard extends StatelessWidget {
  const _ComesOverCard();

  static const _rows = [
    (icon: TdIcons.moon, label: 'Nights and sleep stages'),
    (icon: TdIcons.heartPulse, label: 'Heart rate, HRV and SpO2'),
    (icon: TdIcons.footprints, label: 'Workouts and steps'),
    (icon: TdIcons.waves, label: 'Stress and breathing'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Text(
            'WHAT COMES OVER',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
          for (final row in _rows)
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(row.icon, size: TdSize.sp16, color: colors.acx),
                Text(
                  row.label,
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
        ],
      ),
    );
  }
}
