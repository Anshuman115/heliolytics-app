// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_signals.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// A deleted night: the score and the stages read as placeholders, the card
/// says the night was deleted, and the note says it can come back.
class NightDeleted extends StatelessWidget {
  const NightDeleted({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _DeletedCard(controller: controller),
        const _DeletedStages(),
        NightSignals(
          controller: controller,
          missing: true,
          tone: SignalTone.missing,
          napsText: NightCopy.none,
        ),
      ],
    );
  }
}

class _DeletedCard extends StatelessWidget {
  const _DeletedCard({required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return NightCard(
      gap: TdSize.sp8,
      children: [
        SizedBox(
          height: 17,
          child: Row(
            children: [
              Text(NightCopy.caption, style: nightCaption(context)),
              const Spacer(),
              Text(
                controller.title,
                style: nightSans(size: TdSize.fsLabel, color: colors.mut),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 96,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              NightCopy.dashPair,
              maxLines: 1,
              softWrap: false,
              style: nightSans(
                size: TdSize.fsHero,
                weight: TdWeight.fwBold,
                color: colors.dim,
                letterSpacing: -4,
                height: 1,
              ),
            ),
          ),
        ),
        const _DashBox(height: 22),
        SizedBox(
          height: 27,
          child: Row(
            children: [
              Text(
                NightCopy.sleepDeleted,
                style: nightSans(size: TdSize.fsLabel, color: colors.mut),
              ),
              const Spacer(),
              TdPill(
                label: NightCopy.deletedSleep,
                tone: PillTone.well,
                size: PillSize.regular,
                onTap: () => Get.toNamed<void>(Routes.sleepDeleted),
              ),
            ],
          ),
        ),
        const TdHandNote(NightCopy.backFor7Days, size: TdHandNoteSize.h3),
      ],
    );
  }
}

class _DeletedStages extends StatelessWidget {
  const _DeletedStages();

  static const List<String> _labels = [
    NightCopy.deep,
    NightCopy.rem,
    NightCopy.light,
    NightCopy.awake,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return NightCard(
      gap: TdSize.sp8,
      children: [
        Text(NightCopy.stages, style: nightCaption(context)),
        for (final label in _labels)
          SizedBox(
            height: 18,
            child: Row(
              children: [
                Text(
                  label,
                  style: nightSans(
                    size: TdSize.fsBody,
                    color: colors.dim,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const SizedBox(width: TdSize.sp10),
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _DashBox(height: 10, line: true),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A dashed pill standing in for a number that is gone.
class _DashBox extends StatelessWidget {
  const _DashBox({required this.height, this.line = false});

  final double height;

  /// A stage row's thin line rather than the score's bar.
  final bool line;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return CustomPaint(
      painter: _DashedOutlinePainter(color: line ? colors.dl : colors.dim),
      child: SizedBox(height: height),
    );
  }
}

class _DashedOutlinePainter extends CustomPainter {
  const _DashedOutlinePainter({required this.color});

  static const double _dash = 4;
  static const double _gap = 4;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(TdSize.rPill),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      var start = 0.0;
      while (start < metric.length) {
        final end = (start + _dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(start, end), paint);
        start += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutlinePainter old) => old.color != color;
}
