// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

import 'trends_copy.dart';

/// The whole Trends page shown when a link names a metric the app does not
/// have: the back bar, the empty state and the bottom nav.
class TrendsUnknownMetric extends StatelessWidget {
  const TrendsUnknownMetric({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: ColoredBox(
        color: td.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Column(
            spacing: TdSize.sp10,
            children: [
              _BackBar(controller: controller),
              Expanded(
                // Short content still fills and centres; a taller one scrolls
                // instead of overflowing above the tab bar.
                child: CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: SizedBox(
                          width: 328,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: TdSize.sp12,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: td.well,
                                  borderRadius: BorderRadius.circular(
                                    TdSize.rPill,
                                  ),
                                ),
                                child: Icon(
                                  TdIcons.grip,
                                  size: TdSize.sp26,
                                  color: td.dim,
                                ),
                              ),
                              SizedBox(
                                width: 288,
                                child: Text(
                                  TrendsCopy.unknownTitle,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: TdFont.fontSans,
                                    fontSize: TdSize.fsNum44,
                                    fontWeight: TdWeight.fwBold,
                                    height: 1,
                                    color: td.ink,
                                  ),
                                ),
                              ),
                              Text(
                                TrendsCopy.unknownBody,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: TdFont.fontSans,
                                  fontSize: TdSize.fsBody,
                                  fontWeight: TdWeight.fwRegular,
                                  height: 18 / TdSize.fsBody,
                                  color: td.mut,
                                ),
                              ),
                              TdPill(
                                label: TrendsCopy.unknownPill(
                                  controller.unknownLinkName.value ??
                                      controller.initialMetric ??
                                      TrendsCopy.unknownName,
                                ),
                                tone: PillTone.well,
                              ),
                              TdButton(
                                label: TrendsCopy.unknownBack,
                                icon: TdIcons.arrowLeft,
                                onPressed: controller.backToTrends,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TdTabBar(
                nav: TdNav(
                  active: NavTab.trends,
                  onTap: (tab) => Get.find<ShellNavController>().open(tab),
                ),
                capsule: const LiveGlanceCapsule(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackBar extends StatelessWidget {
  const _BackBar({required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.backToTrends,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.card,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Icon(TdIcons.chevronLeft, size: 18, color: td.ink),
            ),
          ),
          Text(
            TrendsCopy.pageTitle,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitle,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          const Spacer(),
          const _Entry(icon: TdIcons.layoutGrid),
          const _Entry(icon: TdIcons.calendarDays),
          const _Entry(icon: TdIcons.tags, tile: true),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.icon, this.tile = false});

  final IconData icon;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      width: tile ? 28 : 30,
      height: tile ? 28 : 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(tile ? TdSize.rTile : TdSize.rPill),
      ),
      child: Icon(icon, size: 16, color: td.ink),
    );
  }
}
