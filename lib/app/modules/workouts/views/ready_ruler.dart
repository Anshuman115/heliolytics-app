// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The 25-tick ruler under a distance or time goal, with the picked tick and
/// seven labels.
class ReadyRuler extends StatelessWidget {
  const ReadyRuler({
    super.key,
    required this.min,
    required this.max,
    required this.value,
    required this.labels,
    this.onStep,
  }) : assert(labels.length == 7, 'The OpenPencil ruler draws seven labels');

  final double min;
  final double max;
  final double value;
  final List<String> labels;

  /// Called with -1 for a tap on the left half and 1 for the right half.
  final ValueChanged<int>? onStep;

  static const int _tickCount = 25;
  static const double _labelBox = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final span = (max - min).abs() < 0.0001 ? 1.0 : max - min;
    final ratio = ((value - min) / span).clamp(0.0, 1.0);
    final majorEvery = (_tickCount - 1) ~/ (labels.length - 1);
    final pickedLabel = (ratio * (labels.length - 1)).round();
    return Builder(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: onStep == null
            ? null
            : (details) {
                final box = context.findRenderObject() as RenderBox?;
                final width = box?.size.width ?? 0;
                onStep!(details.localPosition.dx < width / 2 ? -1 : 1);
              },
        child: SizedBox(
          height: 48,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp4,
            children: [
              SizedBox(
                height: 30,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    return Stack(
                      children: [
                        for (var index = 0; index < _tickCount; index++)
                          Positioned(
                            left: index * (width - 2) / (_tickCount - 1),
                            bottom: 0,
                            width: 2,
                            height: index % majorEvery == 0 ? 18 : 10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: index % majorEvery == 0
                                    ? colors.df
                                    : colors.dl,
                                borderRadius: BorderRadius.circular(
                                  TdSize.rBar,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: (ratio * width - 2).clamp(0.0, width - 4),
                          top: 0,
                          width: 4,
                          height: 30,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.acx,
                              borderRadius: BorderRadius.circular(TdSize.rBar),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              SizedBox(
                height: 14,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    return Stack(
                      children: [
                        for (var index = 0; index < labels.length; index++)
                          Positioned(
                            left:
                                (index * width / (labels.length - 1) -
                                        _labelBox / 2)
                                    .clamp(0.0, width - _labelBox),
                            width: _labelBox,
                            child: Text(
                              labels[index],
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsCaption,
                                fontWeight: index == pickedLabel
                                    ? TdWeight.fwBold
                                    : TdWeight.fwRegular,
                                color: index == pickedLabel
                                    ? colors.ink
                                    : colors.mut,
                                height: 14 / TdSize.fsCaption,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
