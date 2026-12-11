// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_hero.dart';
import 'package:heliolytics/app/modules/night/views/night_links.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';

/// The failed load: the problem strip with a retry, the hero without numbers,
/// the links and a card that says there is nothing to show.
class NightError extends StatelessWidget {
  const NightError({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdBanner(
          icon: TdIcons.triangleAlert,
          title: NightCopy.unavailable,
          subtitle: NightCopy.couldNotLoad,
          actionLabel: NightCopy.retry,
          onAction: controller.load,
          size: TdBannerSize.problem,
        ),
        NightHero(controller: controller, pending: true),
        NightLinks(controller: controller),
        NightCard(
          gap: TdSize.sp12,
          children: [
            const NightDashes(count: 12, height: 8, radius: TdSize.rXs),
            Text(
              NightCopy.nothingToShow,
              style: nightSans(
                size: TdSize.fsLabel,
                color: context.td.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 28,
          child: Align(
            alignment: Alignment.centerRight,
            child: TdHandNote(
              NightCopy.errorNote,
              size: TdHandNoteSize.h3,
            ),
          ),
        ),
      ],
    );
  }
}
