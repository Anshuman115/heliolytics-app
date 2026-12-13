// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/about/controllers/about_controller.dart';
import 'package:heliolytics/app/modules/about/views/about_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// You and settings, About (Y12): the brand dots, the wordmark, the
/// installed version, the app card with the way into Updates, and the
/// credits card.
class AboutView extends GetView<AboutController> {
  const AboutView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp10,
          children: [
            const _Header(),
            const _BrandDots(),
            const _Wordmark(),
            if (state == AboutPageState.about)
              _VersionRow(controller: controller),
            Text(
              AboutCopy.tagline,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwRegular,
                color: context.td.mut,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            _AppCard(controller: controller),
            const _CreditsCard(),
            const Align(
              alignment: Alignment.centerLeft,
              child: TdHandNote(AboutCopy.note),
            ),
          ],
        ),
      );
    });
  }
}

/// The back bar: back and the title.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              AboutCopy.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 30-day brand dots: three rows of ten, with the accent today dot.
class _BrandDots extends StatelessWidget {
  const _BrandDots();

  static const List<DotKind> _rows = [
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    //
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.low,
    DotKind.low,
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    //
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.today,
    DotKind.good,
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp2,
        bottom: TdSize.sp2,
      ),
      child: SizedBox(
        width: 272,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            for (var row = 0; row < 3; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp8,
                children: [
                  for (var i = 0; i < 10; i++) TdDot(kind: _rows[row * 10 + i]),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// The Helio wordmark: `Helio` in ink, `lytics` muted.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    TextStyle style(Color color) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsNum48,
      fontWeight: TdWeight.fwBold,
      color: color,
      letterSpacing: -2.5,
      height: 1,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp2,
      children: [
        Text(AboutCopy.wordmarkHelio, style: style(colors.ink)),
        Text(AboutCopy.wordmarkLytics, style: style(colors.mut)),
      ],
    );
  }
}

/// The version pill and the build word beside it.
class _VersionRow extends StatelessWidget {
  const _VersionRow({required this.controller});

  final AboutController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final build = AboutCopy.buildLabel(controller);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp8,
      children: [
        TdPill(
          label: AboutCopy.versionPill(controller),
          icon: TdIcons.check,
          tone: PillTone.accent,
          size: PillSize.compact,
        ),
        if (build.isNotEmpty)
          Text(
            build,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
      ],
    );
  }
}

/// The app card: Version, Platform and Strap rows over the Updates entry.
class _AppCard extends StatelessWidget {
  const _AppCard({required this.controller});

  final AboutController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp16,
        TdSize.sp6,
        TdSize.sp16,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ValueRow(
            label: AboutCopy.versionRow,
            value: AboutCopy.versionValue(controller),
          ),
          _ValueRow(label: AboutCopy.platformRow, value: controller.platform),
          _ValueRow(label: AboutCopy.strapRow, value: controller.strapLabel),
          const _UpdatesEntry(),
        ],
      ),
    );
  }
}

/// One label and value line of the app card, 33 px tall.
class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 33,
      child: Row(
        children: [
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwSemibold,
              color: colors.ink,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
      ),
    );
  }
}

/// The Updates entry inside the app card, opening the Updates page.
class _UpdatesEntry extends StatelessWidget {
  const _UpdatesEntry();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed<void>(Routes.updates),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.packageOpen, size: TdSize.sp16, color: colors.acx),
            Text(
              AboutCopy.updatesEntry,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
            const Spacer(),
            Icon(TdIcons.chevronRight, size: TdSize.sp14, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

/// The credits card: MADE WITH, the year, the concept and the stack line.
class _CreditsCard extends StatelessWidget {
  const _CreditsCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          Row(
            children: [
              Text(
                AboutCopy.creditsCaption,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                AboutCopy.creditsYear,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ],
          ),
          Text(
            AboutCopy.creditsTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwSemibold,
              color: colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          Text(
            AboutCopy.creditsSub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}
