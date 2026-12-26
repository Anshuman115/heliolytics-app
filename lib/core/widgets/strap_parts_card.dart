// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/strap_parts_copy.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';

class StrapPartsCard extends StatelessWidget {
  const StrapPartsCard({super.key, required this.readiness});

  final StrapReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final parts = readiness.components;
    final foot = StrapPartsCopy.measured(
      hrvMs: readiness.sleepHrvMs,
      rhrBpm: readiness.sleepRhrBpm,
    );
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
            StrapPartsCopy.title,
            style: note.copyWith(
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          _part(context, TdIcons.activity, StrapPartsCopy.hrv, parts?.hrv),
          _part(
            context,
            TdIcons.thermometer,
            StrapPartsCopy.skinTemp,
            parts?.skinTemp,
          ),
          _part(
            context,
            TdIcons.heart,
            StrapPartsCopy.restingHr,
            parts?.restingHr,
          ),
          _part(
            context,
            TdIcons.wind,
            StrapPartsCopy.breathing,
            parts?.breathing,
          ),
          if (foot != null) Text(foot, style: note),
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
    final name = Text(label, style: style);
    final score = Text(
      StrapPartsCopy.score(value),
      style: style.copyWith(
        fontWeight: TdWeight.fwBold,
        color: value == null ? td.dim : td.ink,
      ),
    );
    final stacked = tdStackedText(context);
    return Semantics(
      container: true,
      label: StrapPartsCopy.spokenScore(label, value),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            spacing: TdSize.sp10,
            children: [
              Icon(icon, size: TdSize.sp16, color: td.acx),
              Expanded(
                child: stacked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [name, score],
                      )
                    : name,
              ),
              if (!stacked) score,
            ],
          ),
          // The key starts a new bar for another day or a part that was
          // missing, so only two known scores of one day move the fill.
          TweenAnimationBuilder<double>(
            key: ValueKey((readiness.dayKey, value == null)),
            tween: Tween(end: (value ?? 0) / 100),
            duration: tdMotion(context, const Duration(milliseconds: 180)),
            curve: Curves.easeOut,
            builder: (context, fill, _) => LinearProgressIndicator(
              value: fill,
              minHeight: TdSize.sp7,
              color: td.ac,
              backgroundColor: td.well,
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
          ),
        ],
      ),
    );
  }
}
