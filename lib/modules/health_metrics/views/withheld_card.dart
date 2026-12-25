// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';

/// Why an estimate is withheld, with the one button that fixes it when the
/// owner can act.
class WithheldCard extends StatelessWidget {
  const WithheldCard({
    super.key,
    required this.caption,
    required this.message,
    this.detail,
    this.actionLabel,
    this.onAction,
  });

  final String caption;
  final String message;

  /// A second, quieter line.
  final String? detail;

  /// The button's words; null draws no button.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: TdSize.lsCaps,
            ),
          ),
          Text(
            message,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: td.ink,
            ),
          ),
          if (detail case final detail?)
            Text(
              detail,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          if (actionLabel case final label?)
            TdButton(label: label, onPressed: onAction),
        ],
      ),
    );
  }
}
