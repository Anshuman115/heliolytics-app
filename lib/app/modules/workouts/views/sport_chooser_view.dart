// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_cta.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_header.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_expanded.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_family_grid.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_first_workout_card.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_loading_skeleton.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_now_card.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_other_families.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_recent_row.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_search_field.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_search_results.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_usual_card.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_usual_missing.dart';

/// Workouts › Sport chooser: search, the usual sports, the recent sports and
/// the six families. It also opens a family and, in change mode, replaces the
/// sport of a workout that is already running.
class SportChooserView extends GetView<SportChooserController> {
  const SportChooserView({super.key, String? tag}) : viewTag = tag;

  final String? viewTag;

  @override
  String? get tag => viewTag;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final status = controller.status.value;
      final failed = status == LoadStatus.failed;
      final offline = controller.offline.value;
      final change = controller.mode == SportChooserMode.change;
      final expanded = controller.expanded.value;
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: colors.bg,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp16,
              TdSize.sp18,
              TdSize.sp16,
              TdSize.sp16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                SportChooserHeader(controller: controller),
                if (failed || offline) _strip(failed: failed),
                if (!change && expanded == null)
                  SportSearchField(controller: controller),
                Expanded(
                  child: switch (status) {
                    LoadStatus.loading => _loadingContent(),
                    LoadStatus.failed => _failedContent(),
                    LoadStatus.ready || LoadStatus.notConfigured => _content(
                      change: change,
                      expanded: expanded,
                    ),
                  },
                ),
                SportChooserCta(controller: controller),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _strip({required bool failed}) => failed
      ? TdBanner(
          icon: TdIcons.cloudOff,
          title: SportChooserCopy.failedTitle,
          subtitle: SportChooserCopy.failedSubtitle,
          actionLabel: SportChooserCopy.retry,
          onAction: () => controller.load(),
          size: TdBannerSize.compact,
        )
      : const TdBanner(
          icon: TdIcons.wifiOff,
          title: SportChooserCopy.offlineTitle,
          subtitle: SportChooserCopy.offlineSubtitle,
          size: TdBannerSize.compact,
        );

  Widget _loadingContent() => _scrolled([
    const SportUsualSkeleton(),
    const SportRecentSkeleton(),
    const _Caption(SportChooserCopy.allSports),
    SportFamilyGrid(controller: controller),
  ]);

  Widget _failedContent() => _scrolled([
    const SportUsualMissing(),
    const _Caption(SportChooserCopy.allSports),
    SportFamilyGrid(controller: controller),
  ]);

  Widget _content({required bool change, required SportFamily? expanded}) {
    if (expanded != null) {
      return _scrolled([
        SportFamilyExpanded(controller: controller, family: expanded),
        SportOtherFamilies(controller: controller, open: expanded),
      ]);
    }
    final querying = controller.query.value.trim().isNotEmpty;
    if (change) {
      return _scrolled([
        SportNowCard(controller: controller),
        SportSearchField(controller: controller),
        if (querying)
          ..._searchContent()
        else ...[
          if (controller.recent.isNotEmpty)
            SportRecentRow(controller: controller),
          const _Caption(SportChooserCopy.allSports),
          SportFamilyGrid(controller: controller),
        ],
      ]);
    }
    if (querying) return _scrolled(_searchContent());
    if (controller.isNewUser) {
      return _scrolled([
        SportFirstWorkoutCard(controller: controller),
        const _Caption(SportChooserCopy.allSports),
        SportFamilyGrid(controller: controller),
      ]);
    }
    return _scrolled([
      if (controller.usual.isNotEmpty) SportUsualCard(controller: controller),
      if (controller.recent.isNotEmpty && !controller.offline.value)
        SportRecentRow(controller: controller),
      const _Caption(SportChooserCopy.allSports),
      SportFamilyGrid(controller: controller),
    ]);
  }

  List<Widget> _searchContent() {
    if (controller.noResults) {
      return [
        SportNoResults(query: controller.query.value.trim()),
        const _Caption(SportChooserCopy.allSports),
        SportFamilyGrid(controller: controller),
      ];
    }
    return [SportSearchResults(controller: controller)];
  }

  Widget _scrolled(List<Widget> children) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: children,
    ),
  );
}

class _Caption extends StatelessWidget {
  const _Caption(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsCaption,
          fontWeight: TdWeight.fwMedium,
          color: colors.mut,
          height: 14 / TdSize.fsCaption,
        ),
      ),
    );
  }
}
