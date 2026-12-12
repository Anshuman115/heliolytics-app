// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_cards.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Goals & recaps › Goals and bests: this week's workouts, the run of weeks,
/// the six bests, the next badge, the badge count and the three link rows.
class GoalsAndBestsView extends GetView<GoalsAndBestsController> {
  const GoalsAndBestsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final off =
          state == GoalsAndBestsPageState.failed ||
          state == GoalsAndBestsPageState.offline;
      final note = _note(state);
      return DayTone(
        state: off ? TdDayState.off : TdDayState.on,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TdScreen(
              top: Padding(
                padding: const EdgeInsets.only(
                  top: TdSize.sp18,
                  bottom: TdSize.sp10,
                ),
                child: _BackBar(controller: controller),
              ),
              padding: TdScreen.screenPadding.copyWith(top: 0),
              bottom: note == null ? null : TdHandNote(note),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: _body(state),
              ),
            ),
            if (state == GoalsAndBestsPageState.aboutSheet)
              BestsAboutSheet(onClose: controller.closeInfo),
            if (controller.bestSheetKind.value != null)
              BestSheet(controller: controller),
          ],
        ),
      );
    });
  }

  String? _note(GoalsAndBestsPageState state) => switch (state) {
    GoalsAndBestsPageState.weekAndBests ||
    GoalsAndBestsPageState.aboutSheet => controller.note,
    GoalsAndBestsPageState.empty => GoalsAndBestsCopy.noteEmpty,
    GoalsAndBestsPageState.loading => GoalsAndBestsCopy.noteLoading,
    GoalsAndBestsPageState.failed => GoalsAndBestsCopy.noteFailed,
    GoalsAndBestsPageState.offline => GoalsAndBestsCopy.noteOffline,
  };

  List<Widget> _body(GoalsAndBestsPageState state) => switch (state) {
    GoalsAndBestsPageState.loading => const [BestsLoading()],
    GoalsAndBestsPageState.failed => [BestsFailed(onRetry: controller.load)],
    GoalsAndBestsPageState.offline => [
      OfflineBanner(controller: controller),
      WeekCard(controller: controller),
      StreakCard(controller: controller),
      BestsCard(controller: controller, showDistanceNote: false),
    ],
    GoalsAndBestsPageState.empty => [
      WeekCard(controller: controller),
      StreakCard(controller: controller),
      BestsCard(controller: controller),
    ],
    GoalsAndBestsPageState.weekAndBests ||
    GoalsAndBestsPageState.aboutSheet => [
      WeekCard(controller: controller),
      StreakCard(controller: controller),
      BestsCard(controller: controller),
      NextBadgeCard(controller: controller),
      BadgesCard(
        controller: controller,
        onAllBadges: () => Get.toNamed<void>(Routes.goalsBadges),
      ),
      BestsRowsCard(
        controller: controller,
        onGoals: () => Get.toNamed<void>(Routes.goals),
      ),
    ],
  };
}

/// The 42 px bar: back, title and the about entry.
class _BackBar extends StatelessWidget {
  const _BackBar({required this.controller});

  final GoalsAndBestsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: Get.back<void>),
          const SizedBox(width: TdSize.sp10),
          Expanded(
            child: Text(
              GoalsAndBestsCopy.title,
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
          TdIconButton(
            icon: TdIcons.info,
            iconSize: 17,
            onPressed: controller.openInfo,
          ),
        ],
      ),
    );
  }
}
