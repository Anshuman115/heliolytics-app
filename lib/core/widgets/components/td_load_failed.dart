// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The card a read that failed leaves in place of its values: the cloud-off
/// tile with a caption over a title, the one-line message, and the Try again
/// button.
///
/// The page decides what else stays around it, such as the links to other
/// screens; the card holds no values.
class TdLoadFailed extends StatelessWidget {
  const TdLoadFailed({
    super.key,
    required this.caption,
    required this.title,
    required this.message,
    required this.tryAgainLabel,
    required this.onTryAgain,
    this.spacing = TdSize.sp10,
  });

  /// The small caps line over the title, such as `PROFILE`.
  final String caption;

  /// The large line, such as `No profile` or `Not loaded`.
  final String title;

  /// The sentence under the hero, such as `Profile didn't load.`
  final String message;

  final String tryAgainLabel;
  final VoidCallback onTryAgain;

  /// The gap between the hero, the message and the button.
  final double spacing;

  static const double _tile = 52;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _tile),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Container(
                width: _tile,
                height: _tile,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                ),
                child: Icon(TdIcons.cloudOff, size: 24, color: colors.onac),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    Text(
                      caption,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwMedium,
                        letterSpacing: TdSize.lsCaps,
                        color: colors.mut,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsH1,
                        fontWeight: TdWeight.fwBold,
                        letterSpacing: -1.2,
                        color: colors.ink,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          message,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBodyLg,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 19 / TdSize.fsBodyLg,
          ),
        ),
        TdButton(
          label: tryAgainLabel,
          icon: TdIcons.refreshCw,
          onPressed: onTryAgain,
        ),
      ],
    );
  }
}
