// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/about/controllers/about_controller.dart';
import 'package:heliolytics/modules/about/views/about_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// You and settings, About (Y12): the brand dots, the brand wordmark, the
/// installed version, the app card with the way into Updates, the usage
/// switch, and the credits card.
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
            const TdBackBar(title: AboutCopy.title),
            const _BrandDots(),
            const TdBrandMark(form: BrandForm.wordmark, height: 40),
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
            if (controller.canShareUsage)
              TdCard(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  TdSize.sp12,
                  TdSize.sp16,
                  TdSize.sp12,
                  TdSize.sp18,
                ),
                child: TdSwitchRow(
                  title: AboutCopy.usageTitle,
                  subtitle: AboutCopy.usageNote,
                  value: controller.sharesUsage,
                  onChanged: (value) =>
                      unawaited(controller.setSharesUsage(value)),
                  dense: true,
                  wrap: true,
                ),
              ),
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
    return TdCard(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp16,
        TdSize.sp6,
        TdSize.sp16,
        TdSize.sp6,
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
          _UpdatesEntry(available: controller.availableVersion),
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
  const _UpdatesEntry({required this.available});

  final String? available;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final version = available;
    return TdTap(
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
            Expanded(
              child: Text(
                version == null ? '' : AboutCopy.updateAvailable(version),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwSemibold,
                  color: colors.acx,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ),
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
    return TdCard(
      width: double.infinity,
      padding: const EdgeInsets.all(TdSize.sp14),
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
