// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/breathing_copy.dart';

/// The Breathing disturbances sheet, drawn over the page with a scrim:
/// the band scale and why the rate moves.
class BreathingInfoSheet extends StatelessWidget {
  const BreathingInfoSheet({super.key, required this.onClose});

  final VoidCallback onClose;

  static const double _height = 346;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: onClose,
          child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: _height,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp10,
              TdSize.sp20,
              TdSize.sp22,
            ),
            decoration: BoxDecoration(
              color: td.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          BreathingCopy.title,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsTitle,
                            fontWeight: TdWeight.fwBold,
                            color: td.ink,
                            letterSpacing: -0.2,
                            height: 22 / TdSize.fsTitle,
                          ),
                        ),
                      ),
                      TdTap(
                        label: HealthMetricsCopy.close,
                        onTap: onClose,
                        child: Icon(TdIcons.x, size: 18, color: td.mut),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp6,
                  children: [
                    SizedBox(
                      height: 10,
                      child: Row(
                        spacing: 3,
                        children: [
                          Expanded(flex: 70, child: _segment(td.dl)),
                          Expanded(flex: 86, child: _segment(td.ac)),
                          Expanded(flex: 126, child: _segment(td.dl)),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 14,
                      child: Row(
                        children: [
                          const Expanded(
                            flex: 70,
                            child: _ScaleWord(BreathingCopy.below),
                          ),
                          const Expanded(
                            flex: 86,
                            child: _ScaleWord(BreathingCopy.yourBand),
                          ),
                          const Expanded(
                            flex: 126,
                            child: _ScaleWord(BreathingCopy.above),
                          ),
                        ].cast<Widget>(),
                      ),
                    ),
                  ],
                ),
                const _Section(
                  caption: BreathingCopy.whatItIs,
                  body: BreathingCopy.whatItIsBody,
                ),
                const _Section(
                  caption: BreathingCopy.bandCaption,
                  body: BreathingCopy.bandFrom,
                ),
                const _Section(
                  caption: BreathingCopy.whyItMoves,
                  body: BreathingCopy.whyItMovesBody,
                ),
                SizedBox(
                  height: 15,
                  child: Text(
                    BreathingCopy.notDiagnosis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ),
                TdButton(label: BreathingCopy.gotIt, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static Widget _segment(Color color) => SizedBox.expand(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
    ),
  );
}

class _ScaleWord extends StatelessWidget {
  const _ScaleWord(this.word);

  final String word;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        word,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwRegular,
          color: context.td.mut,
          height: 14 / TdSize.fsCaption,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.caption, required this.body});

  final String caption;
  final String body;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 14,
          child: Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 19,
          child: Text(
            body,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: td.ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
        ),
      ],
    );
  }
}
