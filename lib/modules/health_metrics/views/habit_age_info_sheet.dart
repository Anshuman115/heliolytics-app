// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_copy.dart';

/// The Habit Age sheet, drawn over the page with a scrim.
class HabitAgeInfoSheet extends StatelessWidget {
  const HabitAgeInfoSheet({super.key, required this.onClose});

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
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: td.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                const SizedBox(height: TdSize.sp12),
                SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          HabitAgeCopy.title,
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
                const SizedBox(height: TdSize.sp12),
                SizedBox(
                  height: 10,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 3,
                    children: [
                      Expanded(flex: 90, child: _segment(td.ac, TdSize.rPill)),
                      Expanded(flex: 100, child: _segment(td.dl, TdSize.rPill)),
                      Expanded(flex: 92, child: _segment(td.dl, TdSize.rPill)),
                    ],
                  ),
                ),
                const SizedBox(height: TdSize.sp6),
                SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      for (final word in const [
                        HabitAgeCopy.younger,
                        HabitAgeCopy.yourAge,
                        HabitAgeCopy.older,
                      ])
                        Expanded(
                          flex: word == HabitAgeCopy.older
                              ? 92
                              : word == HabitAgeCopy.yourAge
                              ? 100
                              : 90,
                          child: Center(
                            child: Text(
                              word,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsCaption,
                                fontWeight: TdWeight.fwRegular,
                                color: td.mut,
                                height: 14 / TdSize.fsCaption,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: TdSize.sp12),
                const _Section(
                  caption: HabitAgeCopy.whatItIs,
                  body: HabitAgeCopy.whatItIsBody,
                ),
                const SizedBox(height: TdSize.sp12),
                const _Section(
                  caption: HabitAgeCopy.howItWorks,
                  body: HabitAgeCopy.howItWorksBody,
                ),
                const SizedBox(height: TdSize.sp12),
                SizedBox(
                  height: 15,
                  child: Text(
                    HabitAgeCopy.notMedical,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ),
                const SizedBox(height: TdSize.sp12),
                TdButton(label: HabitAgeCopy.gotIt, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static Widget _segment(Color color, double radius) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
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
