// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';

/// The Strap's read block at the bottom of the Recovery page: the strap's own
/// score with its four sub-scores, a one-row "not yet" card, or its skeleton.
class RecoveryStrapReadCard extends StatelessWidget {
  const RecoveryStrapReadCard({super.key, required this.state, this.read});

  final StrapReadState state;
  final StrapReadView? read;

  static const String _caption = "STRAP'S READ";
  static const String _estimateCaption = 'STRAP ESTIMATE';
  static const String _ownScore = "Strap's own score";

  static const Map<String, String> _labels = {
    'hrv': 'HRV',
    'skin_temp': 'Skin temp',
    'resting_hr': 'Resting HR',
    'breathing': 'Breathing',
  };

  static const Map<String, IconData> _icons = {
    'hrv': TdIcons.activity,
    'skin_temp': TdIcons.thermometer,
    'resting_hr': TdIcons.heart,
    'breathing': TdIcons.wind,
  };

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final card = BoxDecoration(
      color: td.card,
      borderRadius: BorderRadius.circular(TdSize.rCard),
    );
    if (state == StrapReadState.noneToday) {
      return Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp6,
          horizontal: TdSize.sp20,
        ),
        decoration: card,
        child: const _ScoreRow(
          icon: TdIcons.gauge,
          label: "Strap's read",
          value: 'Not yet',
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: card,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: state == StrapReadState.loading ? TdSize.sp12 : TdSize.sp8,
        children: state == StrapReadState.loading
            ? _loading(context)
            : _loaded(context),
      ),
    );
  }

  List<Widget> _loading(BuildContext context) => [
    _captionText(context, _caption),
    for (var i = 0; i < 4; i++)
      Container(
        height: TdSize.sp12,
        decoration: BoxDecoration(
          color: context.td.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
      ),
  ];

  List<Widget> _loaded(BuildContext context) {
    final td = context.td;
    final reading = read;
    final scores = reading?.scores ?? const <StrapScoreRead>[];
    final foot = _foot(reading);
    return [
      _captionText(
        context,
        state == StrapReadState.estimateOnly ? _estimateCaption : _caption,
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            '${reading?.score ?? 0}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsNum36,
              fontWeight: TdWeight.fwBold,
              letterSpacing: -1,
              color: td.ink,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp6,
              horizontal: TdSize.sp12,
            ),
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Text(
              _ownScore,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < scores.length; i++)
            SizedBox(
              height: 33,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _ScoreRow(
                    icon: _icons[scores[i].name] ?? TdIcons.activity,
                    label: _labels[scores[i].name] ?? scores[i].name,
                    value: scores[i].value ?? '\u2014',
                  ),
                  if (i < scores.length - 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -0.5,
                      height: 1,
                      child: ColoredBox(color: td.line),
                    ),
                ],
              ),
            ),
        ],
      ),
      if (foot != null)
        Text(
          foot,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
    ];
  }

  Text _captionText(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      color: context.td.mut,
    ),
  );

  /// `Sleep HRV 62 ms · RHR 66`; null when the strap recorded neither.
  static String? _foot(StrapReadView? read) {
    final parts = [
      if (read?.sleepHrvMs != null) 'Sleep HRV ${read!.sleepHrvMs} ms',
      if (read?.sleepRhrBpm != null) 'RHR ${read!.sleepRhrBpm}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// One 33 px row of the block: an icon, a label and its value.
class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 33,
      child: Row(
        children: [
          Icon(icon, size: 17, color: td.acx),
          const SizedBox(width: TdSize.sp10),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwMedium,
              color: td.ink,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}
