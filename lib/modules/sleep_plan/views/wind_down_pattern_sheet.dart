// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/wind_down_pattern.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_buzz_bars.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_copy.dart';

/// The pattern sheet: the four buzz patterns with their bars, the strap test
/// buzz and the save.
class WindDownPatternSheet extends StatelessWidget {
  const WindDownPatternSheet({super.key, required this.controller});

  final WindDownReminderController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _sheet(context));

  /// The sheet's content. Every read of the draft sits in this Obx, so the
  /// picked row and Test redraw as they change.
  Widget _sheet(BuildContext context) {
    final td = context.td;
    final testing = controller.testing.value;
    final failed = controller.testFailed.value;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: controller.closePatternSheet,
            child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 396,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp12,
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
              spacing: TdSize.sp10,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                Text(
                  WindDownCopy.sheetCaption,
                  style: _sans(
                    size: TdSize.fsCaption,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                for (final pattern in WindDownPattern.values)
                  _PatternRow(
                    pattern: pattern,
                    selected: controller.draftPattern.value == pattern,
                    onTap: () => controller.selectPattern(pattern),
                  ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    Expanded(
                      child: _SheetButton(
                        icon: testing ? TdIcons.loader : TdIcons.play,
                        label: testing
                            ? WindDownCopy.testing
                            : failed
                            ? WindDownCopy.testFailed
                            : WindDownCopy.test,
                        fill: td.well,
                        color: controller.canTestBuzz ? td.ink : td.dim,
                        onTap: controller.canTestBuzz && !testing
                            ? controller.testBuzz
                            : null,
                      ),
                    ),
                    Expanded(
                      child: _SheetButton(
                        icon: TdIcons.check,
                        label: WindDownCopy.save,
                        fill: td.ac,
                        color: td.onac,
                        onTap: controller.savePattern,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PatternRow extends StatelessWidget {
  const _PatternRow({
    required this.pattern,
    required this.selected,
    required this.onTap,
  });

  final WindDownPattern pattern;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: Container(
        height: 39,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        decoration: BoxDecoration(
          color: selected ? td.well : null,
          border: selected ? null : Border.all(color: td.line),
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? td.dg : null,
                border: selected ? null : Border.all(color: td.dl),
              ),
            ),
            Text(
              pattern.label,
              style: _sans(
                size: TdSize.fsBodyLg,
                weight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
              ),
            ),
            const Spacer(),
            WindDownBuzzBars(steps: pattern.barMs),
          ],
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.icon,
    required this.label,
    required this.fill,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color fill;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            Icon(icon, size: 18, color: color),
            Text(
              label,
              style: _sans(
                size: TdSize.fsTitleSm,
                weight: TdWeight.fwBold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _sans({
  double size = TdSize.fsBody,
  FontWeight weight = TdWeight.fwRegular,
  Color? color,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);
