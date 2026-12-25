// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/strap_readiness_copy.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';

class StrapReadinessCard extends StatelessWidget {
  const StrapReadinessCard({super.key, required this.readiness});

  final StrapReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final parts = readiness.components;
    final foot = [
      if (readiness.sleepHrvMs case final ms?) StrapReadinessCopy.sleepHrv(ms),
      if (readiness.sleepRhrBpm case final bpm?)
        StrapReadinessCopy.sleepRhr(bpm),
    ].join(' · ');
    final note = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      color: td.mut,
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Text(
            StrapReadinessCopy.title,
            style: note.copyWith(
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          Text(
            '${readiness.score}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsNum36,
              fontWeight: TdWeight.fwBold,
              letterSpacing: -1,
              color: td.ink,
            ),
          ),
          Text(StrapReadinessCopy.ownWorking, style: note),
          _part(context, TdIcons.activity, StrapReadinessCopy.hrv, parts?.hrv),
          _part(
            context,
            TdIcons.thermometer,
            StrapReadinessCopy.skinTemp,
            parts?.skinTemp,
          ),
          _part(
            context,
            TdIcons.heart,
            StrapReadinessCopy.restingHr,
            parts?.restingHr,
          ),
          _part(
            context,
            TdIcons.wind,
            StrapReadinessCopy.breathing,
            parts?.breathing,
          ),
          if (foot.isNotEmpty) Text(foot, style: note),
        ],
      ),
    );
  }

  Widget _part(BuildContext context, IconData icon, String label, int? value) {
    final td = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBody,
      fontWeight: TdWeight.fwMedium,
      color: td.ink,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            Icon(icon, size: TdSize.sp16, color: td.acx),
            Expanded(child: Text(label, style: style)),
            Text(
              value?.toString() ?? StrapReadinessCopy.missing,
              style: style.copyWith(
                fontWeight: TdWeight.fwBold,
                color: value == null ? td.dim : td.ink,
              ),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: (value ?? 0) / 100,
          minHeight: TdSize.sp7,
          color: td.ac,
          backgroundColor: td.well,
          borderRadius: BorderRadius.circular(TdSize.rXs),
          semanticsLabel: label,
        ),
      ],
    );
  }
}
