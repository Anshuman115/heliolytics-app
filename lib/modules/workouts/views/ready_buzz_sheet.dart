// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

/// The Buzz above sheet, drawn over Ready with a scrim: the switch, the limit
/// and Done. Close, back or a tap on the scrim leaves without saving.
class ReadyBuzzSheet extends StatelessWidget {
  const ReadyBuzzSheet({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp22,
        TdSize.sp16,
        TdSize.sp22,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
          bottom: Radius.circular(TdSize.rScreen),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: TdSheetContent(
            open: () => controller.buzzSheetOpen.value,
            builder: (_) => _content(colors),
          ),
        ),
      ),
    );
  }

  Widget _content(TdColors colors) {
    final on = controller.buzzOn.value;
    final bpm = controller.buzzBpm.value;
    final saving = controller.buzzSaving.value;
    final canStep = on && !saving;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        const Align(alignment: Alignment.centerLeft, child: TdGrabHandle()),
        Row(
          children: [
            Expanded(
              child: Text(
                ReadyCopy.heartRate,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  color: colors.mut,
                ),
              ),
            ),
            TdTap(
              label: ReadyCopy.close,
              onTap: saving ? null : controller.closeBuzzSheet,
              child: Icon(TdIcons.x, size: 16, color: colors.mut),
            ),
          ],
        ),
        Text(
          ReadyCopy.buzzAbove,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsH2,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TdTap.minReach),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Expanded(
                child: Text(
                  ReadyCopy.buzzMyStrap,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.ink,
                  ),
                ),
              ),
              TdToggle(
                label: ReadyCopy.buzzMyStrap,
                value: on,
                onChanged: saving ? null : controller.setBuzzOn,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp26),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              _stepper(
                TdIcons.minus,
                canStep && bpm > ReadyController.buzzMinBpm
                    ? () => controller.stepBuzz(-1)
                    : null,
              ),
              Expanded(child: _value(colors, bpm, on)),
              _stepper(
                TdIcons.plus,
                canStep && bpm < ReadyController.buzzMaxBpm
                    ? () => controller.stepBuzz(1)
                    : null,
              ),
            ],
          ),
        ),
        if (controller.buzzSaveFailed.value)
          Text(
            ReadyCopy.buzzSaveFailed,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwSemibold,
              color: colors.ink,
            ),
          ),
        TdButton(
          label: ReadyCopy.done,
          height: 44,
          radius: TdSize.rXl,
          onPressed: saving ? null : () => unawaited(controller.saveBuzz()),
        ),
      ],
    );
  }

  Widget _stepper(IconData icon, VoidCallback? onTap) => TdStepper(
    icon: icon,
    onTap: onTap,
    size: 48,
    iconSize: 22,
    fadeWhenDisabled: true,
  );

  /// The limit and its unit, scaled down rather than cut at large text sizes.
  Widget _value(TdColors colors, int bpm, bool on) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: TdSize.sp6,
      children: [
        Text(
          '$bpm',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontFeatures: tdTabularFigures,
            fontSize: TdSize.fsDisplaySm,
            fontWeight: TdWeight.fwBold,
            color: on ? colors.ink : colors.dim,
          ),
        ),
        Text(
          ReadyCopy.bpm,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: on ? colors.mut : colors.dim,
          ),
        ),
      ],
    ),
  );
}
