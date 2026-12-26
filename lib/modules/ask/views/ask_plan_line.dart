// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';

/// Opens the page where ChatGPT shows and limits what this app uses.
void openChatGptUsage() => unawaited(
  launchUrl(
    Uri.https('chatgpt.com', '/settings/usage'),
    mode: LaunchMode.externalApplication,
  ),
);

/// Says that questions count against the owner's ChatGPT plan. OpenAI's rules
/// ask for this line and its link near the input.
class AskPlanLine extends StatelessWidget {
  const AskPlanLine({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwRegular,
      height: 14 / TdSize.fsCaption,
      color: colors.mut,
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp8,
      children: [
        Text(AskCopy.usingPlan, style: style),
        TdTap(
          onTap: openChatGptUsage,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: TdSize.sp4),
            child: Text(
              AskCopy.manageUsage,
              style: style.copyWith(
                color: colors.ink,
                fontWeight: TdWeight.fwBold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
