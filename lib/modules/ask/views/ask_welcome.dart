// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';

/// A new chat: what to ask here and the questions to start with.
class AskWelcome extends StatelessWidget {
  const AskWelcome({super.key, required this.starters, required this.onAsk});

  final List<AskStarter> starters;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp6,
              TdSize.sp12,
              TdSize.sp6,
              TdSize.sp10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp6,
              children: [
                Text(
                  AskCopy.welcome,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwBold,
                    letterSpacing: -0.6,
                    height: 31 / TdSize.fsH2,
                    color: colors.ink,
                  ),
                ),
                Text(
                  AskCopy.welcomeLine,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    height: 19 / TdSize.fsBody,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
          ),
          for (final question in starters.map(AskCopy.starter))
            TdTap(
              onTap: () => onAsk(question),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: TdSize.sp16,
                  vertical: TdSize.sp12,
                ),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(TdSize.rButton),
                ),
                child: Row(
                  spacing: TdSize.sp10,
                  children: [
                    Expanded(
                      child: Text(
                        question,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBody,
                          fontWeight: TdWeight.fwMedium,
                          height: 18 / TdSize.fsBody,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    Icon(TdIcons.chevronRight, size: 14, color: colors.dim),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The new chat while the AI settings load.
class AskWelcomeSkeleton extends StatelessWidget {
  const AskWelcomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: TdSize.sp16),
        const TdSkeleton(width: 220, height: 26, tone: SkeletonTone.dl),
        const SizedBox(height: TdSize.sp10),
        const TdSkeleton(width: 160, height: 14, tone: SkeletonTone.dl),
        const SizedBox(height: TdSize.sp18),
        for (var row = 0; row < AskController.starterCount; row++)
          const Padding(
            padding: EdgeInsets.only(bottom: TdSize.sp8),
            child: TdSkeleton(
              height: 48,
              radius: TdSize.rButton,
              tone: SkeletonTone.card,
            ),
          ),
      ],
    ),
  );
}
