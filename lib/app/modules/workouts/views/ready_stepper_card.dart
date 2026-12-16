// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/components/td_stepper.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// A card of 52 px stepper rows, used by every setup that counts something.
class ReadyStepperCard extends StatelessWidget {
  const ReadyStepperCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp4,
      ),
      child: Column(children: rows),
    );
  }
}

/// One label, the minus and plus circles and the value between them.
class ReadyStepRow extends StatelessWidget {
  const ReadyStepRow({
    super.key,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 52,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwSemibold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
          TdStepper(
            icon: TdIcons.minus,
            onTap: onMinus,
            size: 34,
            iconSize: 16,
          ),
          SizedBox(
            width: 54,
            child: Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 20 / TdSize.fsTitleSm,
              ),
            ),
          ),
          TdStepper(icon: TdIcons.plus, onTap: onPlus, size: 34, iconSize: 16),
        ],
      ),
    );
  }
}
